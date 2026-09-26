require "test_helper"

class Organizations::GroupAccessTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "refuses emptying owners and attaching a role above the actor" do
    Tenancy::Record.with_tenant("acme") do
      owners = Organizations::Group.find_by!(identifier: "owners")
      assert_not owners.replace_members!([])
      assert owners.errors.of_kind?(:base, :last_owner)

      member = Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password"
      )
      owner_role = Organizations::Role.find_by!(identifier: "owner")
      design = Organizations::Group.create!(identifier: "design")

      assert_not design.replace_roles!([ owner_role.id ], actor: member)
      assert design.errors.of_kind?(:base, :escalation)
    end
  end
end
