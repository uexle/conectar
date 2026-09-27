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
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      assert_not owners.replace_members!([], actor: owner)
      assert owners.errors.of_kind?(:base, :last_owner)

      member = Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password"
      )
      owner_role = Organizations::Role.find_by!(identifier: "owner")
      design = Organizations::Group.create!(name: "Design")

      assert_not design.replace_roles!([ owner_role.id ], actor: member)
      assert design.errors.of_kind?(:base, :escalation)
    end
  end

  test "own scope lists only memberships and blocks joining a stronger group" do
    Tenancy::Record.with_tenant("acme") do
      limited_role = Organizations::Role.create!(name: "Group editor")
      limited_role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      limited_group = Organizations::Group.create!(name: "Limited")
      limited_group.group_roles.create!(role: limited_role)

      user = Organizations::User.create!(
        first_name: "Lim", last_name: "Ited", email: "limited@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group: limited_group)

      visible = Organizations::Group.visible_to(user, action: :update)
      assert_equal [ limited_group.id ], visible.pluck(:id)

      owners = Organizations::Group.find_by!(identifier: "owners")
      assert_not owners.manageable_by?(user)
      assert_not owners.replace_members!([ user.id ], actor: user)
      assert owners.errors.of_kind?(:base, :escalation)
      assert_not owners.organizations_users.exists?(user.id)
    end
  end
end
