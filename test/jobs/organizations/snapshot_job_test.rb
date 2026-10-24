require "test_helper"
require "fugit"

class Organizations::SnapshotJobTest < ActiveJob::TestCase
  setup do
    @default_root = Tenancy::Snapshot.root
    Tenancy::Snapshot.root = Pathname(Dir.mktmpdir)
    Tenancy::Record.create_tenant("snapjoba")
    Tenancy::Record.create_tenant("snapjobb")
  end

  teardown do
    destroy_tenant "snapjobb", "snapjoba"
    FileUtils.rm_rf(Tenancy::Snapshot.root)
    Tenancy::Snapshot.root = @default_root
  end

  test "copies only the tenant it runs in" do
    Tenancy::Record.with_tenant("snapjoba") { Organizations::SnapshotJob.perform_now }

    assert_equal 1, Tenancy::Snapshot.all("snapjoba").size
    assert_empty Tenancy::Snapshot.all("snapjobb")
  end

  # Only this test's tenants run: a fixture tenant holds the test transaction, inside which SQLite refuses VACUUM.
  test "the schedule enqueues one job per tenant and each copies its own tenant" do
    Tenancy::Record.without_tenant do
      assert_enqueued_jobs Tenancy::Record.tenants.size, only: Organizations::SnapshotJob do
        eval(recurring_task["command"]) # rubocop:disable Security/Eval
      end
      perform_enqueued_jobs(only: ->(job) { job["tenant"].in?(%w[ snapjoba snapjobb ]) })
    end

    %w[ snapjoba snapjobb ].each { |slug| assert_equal 1, Tenancy::Snapshot.all(slug).size }
  end

  test "a tenant that fails raises in its own job and leaves the others copied" do
    original = Tenancy::Snapshot::Sqlite.method(:dump)
    Tenancy::Snapshot::Sqlite.define_singleton_method(:dump) do |path|
      raise ActiveRecord::StatementInvalid, "database is locked" if Tenancy::Record.current_tenant == "snapjoba"

      original.call(path)
    end

    assert_raises(ActiveRecord::StatementInvalid) { Tenancy::Record.with_tenant("snapjoba") { Organizations::SnapshotJob.perform_now } }
    Tenancy::Record.with_tenant("snapjobb") { Organizations::SnapshotJob.perform_now }

    assert_empty Tenancy::Snapshot.all("snapjoba")
    assert_equal 1, Tenancy::Snapshot.all("snapjobb").size
  ensure
    Tenancy::Snapshot::Sqlite.singleton_class.remove_method(:dump) if Tenancy::Snapshot::Sqlite.singleton_class.method_defined?(:dump, false)
  end

  test "is registered as a weekly recurring task in production" do
    assert_match(/\ATenancy::Record\.with_each_tenant \{ Organizations::SnapshotJob\.perform_later \}\z/, recurring_task["command"])
    assert_equal "0 3 * * 0", Fugit.parse(recurring_task["schedule"]).to_cron_s
  end

  private
  def recurring_task
    YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "snapshot_organizations")
  end
end
