require "test_helper"

class Tenancy::IdentifierTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "normalizes identifiers and blocks protected names" do
    Tenancy::Record.with_tenant("acme") do
      group = Organizations::Group.create!(identifier: "  design  ")
      assert_equal "design", group.identifier

      reserved = Organizations::Group.new(identifier: "owners")
      assert_not reserved.valid?
      assert reserved.errors.of_kind?(:identifier, :protected)

      owners = Organizations::Group.find_by!(identifier: "owners")
      assert owners.protected_record?
      owners.identifier = "admins"
      assert_not owners.valid?
      assert owners.errors.of_kind?(:identifier, :protected)
      assert_not owners.destroy
      assert owners.errors.of_kind?(:base, :protected)

      owner = Organizations::Role.find_by!(identifier: "owner")
      assert owner.protected_record?
      assert_not owner.destroy
    end
  end
end
