require "test_helper"

class Authorization::ShieldTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "seed groups and roles cannot be renamed or destroyed" do
    Tenancy::Record.with_tenant("acme") do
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
