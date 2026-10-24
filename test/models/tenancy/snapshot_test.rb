require "test_helper"
require "rake"

class Tenancy::SnapshotTest < ActiveSupport::TestCase
  setup do
    @default_root = Tenancy::Snapshot.root
    Tenancy::Snapshot.root = Pathname(Dir.mktmpdir)
    Tenancy::Record.create_tenant("snapa")
    Tenancy::Record.create_tenant("snapb")
  end

  teardown do
    destroy_tenant "snapa", "snapb"
    FileUtils.rm_rf(Tenancy::Snapshot.root)
    Tenancy::Snapshot.root = @default_root
  end

  test "take writes a copy of the tenant database under its own directory" do
    Tenancy::Record.with_tenant("snapa") { Organizations::Group.create!(name: "Before") }

    path = Tenancy::Snapshot.take("snapa")

    assert_equal Tenancy::Snapshot.root.join("snapa"), path.dirname
    assert_includes group_names_in(path), "Before"
    assert_equal [ path ], Tenancy::Snapshot.all("snapa")
    assert_empty Tenancy::Snapshot.all("snapb")
  end

  test "take copies a write that is still in the WAL of an open connection" do
    Tenancy::Record.with_tenant("snapa") do
      assert_equal "wal", Organizations::Group.connection.select_value("PRAGMA journal_mode")
      Organizations::Group.create!(name: "In the WAL")

      assert_includes group_names_in(Tenancy::Snapshot.take("snapa")), "In the WAL"
    end
  end

  test "restore brings the tenant back to the snapshot and leaves it usable" do
    group = Tenancy::Record.with_tenant("snapa") { Organizations::Group.create!(name: "Before") }
    path = Tenancy::Snapshot.take("snapa")
    expected = Tenancy::Record.with_tenant("snapa") { Organizations::Group.order(:id).pluck(:name) }
    Tenancy::Record.with_tenant("snapa") do
      group.update!(name: "After")
      Organizations::Group.create!(name: "Extra")
    end

    Tenancy::Snapshot.restore("snapa", path)

    Tenancy::Record.with_tenant("snapa") do
      assert_equal expected, Organizations::Group.order(:id).pluck(:name)
      Organizations::Group.create!(name: "Written after the restore")
      assert Organizations::Group.exists?(name: "Written after the restore")
    end
  end

  test "restore refuses a missing file or a snapshot of another tenant without touching the database" do
    Tenancy::Record.with_tenant("snapb") { Organizations::Group.create!(name: "From b") }
    other = Tenancy::Snapshot.take("snapb")
    Tenancy::Snapshot.take("snapa")
    Tenancy::Record.with_tenant("snapa") { Organizations::Group.create!(name: "Kept") }

    assert_raises(ArgumentError) { Tenancy::Snapshot.restore("snapa", other) }
    assert_raises(ArgumentError) { Tenancy::Snapshot.restore("snapa", Tenancy::Snapshot.root.join("snapa", "missing")) }

    Tenancy::Record.with_tenant("snapa") do
      assert Organizations::Group.exists?(name: "Kept")
      assert_not Organizations::Group.exists?(name: "From b")
    end
  end

  test "keeps the four most recent snapshots of a tenant and leaves the others alone" do
    kept_of_b = 2.times.map { Tenancy::Snapshot.take("snapb") }
    taken = 5.times.map { Tenancy::Snapshot.take("snapa") }

    assert_equal taken.last(Tenancy::Snapshot::KEEP), Tenancy::Snapshot.all("snapa")
    assert_equal kept_of_b, Tenancy::Snapshot.all("snapb")
  end

  test "an adapter without a strategy raises instead of falling back" do
    assert_equal Tenancy::Snapshot::Sqlite, Tenancy::Snapshot.strategy_for("sqlite3")
    assert_raises(NotImplementedError) { Tenancy::Snapshot.strategy_for("postgresql") }
  end

  test "the restore task delegates to the facade and aborts without its arguments" do
    group = Tenancy::Record.with_tenant("snapa") { Organizations::Group.create!(name: "Before") }
    path = Tenancy::Snapshot.take("snapa")
    Tenancy::Record.with_tenant("snapa") { group.update!(name: "After") }

    assert_raises(SystemExit) { capture_io { run_restore_task("SLUG" => "snapa") } }
    assert_equal "After", Tenancy::Record.with_tenant("snapa") { group.reload.name }

    capture_io { run_restore_task("SLUG" => "snapa", "SNAPSHOT" => path.to_s) }
    assert_equal "Before", Tenancy::Record.with_tenant("snapa") { group.reload.name }
  end

  private
  def group_names_in(path)
    db = SQLite3::Database.new(path.to_s, readonly: true)
    db.execute("SELECT name FROM organizations_groups").flatten
  ensure
    db&.close
  end

  def run_restore_task(env)
    Rails.application.load_tasks unless Rake::Task.task_defined?("tenants:restore")
    task = Rake::Task["tenants:restore"]
    task.reenable
    previous = ENV.to_h.slice("SLUG", "SNAPSHOT")
    ENV.delete("SLUG")
    ENV.delete("SNAPSHOT")
    ENV.update(env)
    task.invoke
  ensure
    ENV.delete("SLUG")
    ENV.delete("SNAPSHOT")
    ENV.update(previous)
  end
end
