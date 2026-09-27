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

  test "assigns a random identifier from the name and protects seed tokens" do
    Tenancy::Record.with_tenant("acme") do
      group = Organizations::Group.create!(name: "  Design  ")
      assert_equal "Design", group.name
      assert_match(/\A[a-z0-9]{12}\z/, group.identifier)

      reserved = Organizations::Group.new(identifier: "owners", name: "Hijack")
      assert_not reserved.valid?
      assert reserved.errors.of_kind?(:identifier, :protected)

      owners = Organizations::Group.find_by!(identifier: "owners")
      assert_equal "Owners", owners.name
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
