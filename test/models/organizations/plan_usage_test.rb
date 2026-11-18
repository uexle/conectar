require "test_helper"

class Organizations::PlanUsageTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "planusage")
  end

  teardown do
    destroy_tenant "planusage"
    Platform::Organization.where(slug: "planusage").delete_all
  end

  test "counts projects, the tables that count and people against the Test plan" do
    Tenancy::Record.with_tenant("planusage") do
      Organizations::Project.order(:id).first.models.create!(name: "Draft", identifier: "drafts")
      usage = Organizations::PlanUsage.new("planusage")

      assert usage.limited?
      assert_equal [ [ :projects, 1, 5 ], [ :tables, 0, 30 ], [ :people, 1, 15 ] ], usage.rows.map { |row| [ row.key, row.count, row.limit ] }
      assert_empty usage.near_limit

      3.times { |index| Organizations::Project.create!(name: "Extra #{index}") }
      assert_equal [ :projects ], Organizations::PlanUsage.new("planusage").near_limit.map(&:key)
    end
  end

  test "has no ceiling to warn about on the Standard plan" do
    Platform::Organization.find_by!(slug: "planusage").update!(plan: "standard")
    Tenancy::Record.with_tenant("planusage") do
      4.times { |index| Organizations::Project.create!(name: "Extra #{index}") }
      usage = Organizations::PlanUsage.new("planusage")

      assert_not usage.limited?
      assert_empty usage.near_limit
    end
  end

  test "a row is near its ceiling from 80 %" do
    assert Organizations::PlanUsage::Row.new(:tables, 24, 30).near?
    assert_not Organizations::PlanUsage::Row.new(:tables, 23, 30).near?
  end
end
