require "test_helper"

# The mechanism through Platform::Setting (no tenant needed) with a section declared only here.
class Settings::StoreTest < ActiveSupport::TestCase
  setup do
    @sections = Platform::Setting.sections
    Platform::Setting.section(:limits) do
      integer :max_projects, default: 5
      boolean :signups_open, default: true
    end
  end

  teardown { Platform::Setting.sections = @sections }

  test "reads the default without a row" do
    assert_empty Platform::Setting.all
    assert_equal 5, Platform::Setting[:limits].max_projects
    assert Platform::Setting[:limits].signups_open
  end

  test "the first write creates the row and audits the change from the default" do
    assert Platform::Setting[:limits].update(max_projects: "8")

    assert_equal [ [ "limits.max_projects", 8 ] ], Platform::Setting.pluck(:key, :value)
    assert_equal 8, Platform::Setting[:limits].max_projects
    event = Platform::AuditEvent.find_by!(action: "setting.created")
    assert_equal({ "value" => [ 5, 8 ] }, event.diff)
    assert_equal "Platform::Setting", event.auditable_type
    assert_equal "Max projects", event.auditable_label
  end

  test "going back to the default keeps the row" do
    assert Platform::Setting[:limits].update(max_projects: 8)
    assert Platform::Setting[:limits].update(max_projects: 5)

    assert_equal [ [ "limits.max_projects", 5 ] ], Platform::Setting.pluck(:key, :value)
    assert_equal({ "value" => [ 8, 5 ] }, Platform::AuditEvent.find_by!(action: "setting.updated").diff)
  end

  test "changing two parameters records one event per key and an unchanged form records none" do
    assert_difference -> { Platform::AuditEvent.where(action: "setting.created").count }, 2 do
      assert Platform::Setting[:limits].update(max_projects: 8, signups_open: false)
    end

    assert_no_difference -> { Platform::AuditEvent.count } do
      assert Platform::Setting[:limits].update(max_projects: 8, signups_open: "0")
    end
    assert_equal 2, Platform::Setting.count
  end

  test "a row only takes a declared key and a value of the declared type" do
    unknown = Platform::Setting.new(key: "limits.unknown", value: 1)
    assert_not unknown.valid?
    assert unknown.errors.added?(:key, :inclusion)

    wrong_type = Platform::Setting.new(key: "limits.max_projects", value: "eight")
    assert_not wrong_type.valid?
    assert wrong_type.errors.added?(:value, :invalid)
  end

  test "a row whose key left the registry is ignored on read" do
    Platform::Setting.insert_all!([ { key: "gone.flag", value: true } ])

    assert_equal 5, Platform::Setting[:limits].max_projects
    assert_raises(KeyError) { Platform::Setting[:gone] }
  end

  test "loads every row once per request and a write drops what was loaded" do
    assert_queries_count(1) do
      Platform::Setting[:limits].max_projects
      Platform::Setting[:limits].signups_open
    end

    Platform::Setting.create!(key: "limits.max_projects", value: 9)

    assert_queries_count(1) { assert_equal 9, Platform::Setting[:limits].max_projects }
  end

  test "a new request reads again" do
    assert_equal 5, Platform::Setting[:limits].max_projects
    Platform::Setting.insert_all!([ { key: "limits.max_projects", value: 7 } ])
    assert_equal 5, Platform::Setting[:limits].max_projects

    Current.reset

    assert_equal 7, Platform::Setting[:limits].max_projects
  end
end
