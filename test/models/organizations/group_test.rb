require "test_helper"

class Organizations::GroupTest < ActiveSupport::TestCase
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

  test "refuses member ids outside the actor's visible users" do
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew editor")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      role.permissions.create!(project: "*", resource: "users", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)

      editor = Organizations::User.create!(
        first_name: "Ed", last_name: "Itor", email: "editor@example.com", password: "password",
        skip_default_group: true
      )
      editor.memberships.create!(group:)
      outsider = Organizations::User.create!(
        first_name: "Out", last_name: "Sider", email: "outside@example.com", password: "password"
      )

      assert_not group.replace_members!([ editor.id, outsider.id ], actor: editor)
      assert group.errors.of_kind?(:base, :escalation)
      assert_not group.reload.organizations_users.exists?(outsider.id)
    end
  end

  test "refuses role ids outside the actor's visible roles" do
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew editor")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      role.permissions.create!(project: "*", resource: "roles", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)

      editor = Organizations::User.create!(
        first_name: "Ed", last_name: "Itor", email: "editor2@example.com", password: "password",
        skip_default_group: true
      )
      editor.memberships.create!(group:)
      hidden = Organizations::Role.create!(name: "Hidden role")
      hidden.permissions.create!(project: "*", resource: "projects", action: "read", scope: "own")

      assert_not group.replace_roles!([ role.id, hidden.id ], actor: editor)
      assert group.errors.of_kind?(:base, :escalation)
      assert_not group.reload.roles.exists?(hidden.id)
    end
  end

  test "replace_members! and replace_roles! leave one event each, not one per row" do
    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      ana = Organizations::User.create!(first_name: "Ana", last_name: "Silva", email: "ana@example.com", password: "password", skip_default_group: true)
      bob = Organizations::User.create!(first_name: "Bob", last_name: "Souza", email: "bob@example.com", password: "password", skip_default_group: true)
      role = Organizations::Role.create!(name: "Reader")
      group = Organizations::Group.create!(name: "Design")
      Organizations::AuditEvent.delete_all

      assert group.replace_members!([ ana.id, bob.id ], actor: owner)
      assert group.replace_members!([ bob.id ], actor: owner)
      assert group.replace_roles!([ role.id ], actor: owner)

      members = Organizations::AuditEvent.where(action: "group.members_changed").order(:id)
      assert_equal({ "added" => [ ana.audit_label, bob.audit_label ] }, members.first.diff)
      assert_equal({ "removed" => [ ana.audit_label ] }, members.last.diff)
      assert_equal({ "added" => [ "Reader" ] }, Organizations::AuditEvent.find_by!(action: "group.roles_changed").diff)
      assert_equal 3, Organizations::AuditEvent.count, "membership and group role rows have no event of their own"
    end
  end

  test "refuses a role the actor covers but cannot see" do
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Crew editor")
      role.permissions.create!(project: "*", resource: "groups", action: "manage", scope: "own")
      role.permissions.create!(project: "*", resource: "roles", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Crew")
      group.group_roles.create!(role:)

      editor = Organizations::User.create!(
        first_name: "Ed", last_name: "Itor", email: "editor3@example.com", password: "password",
        skip_default_group: true
      )
      editor.memberships.create!(group:)
      hidden = Organizations::Role.create!(name: "Hidden reader")
      hidden.permissions.create!(project: "*", resource: "groups", action: "read", scope: "own")
      assert hidden.covered_by?(editor)

      assert_not group.replace_roles!([ role.id, hidden.id ], actor: editor)
      assert group.errors.of_kind?(:base, :escalation)
      assert_not group.reload.roles.exists?(hidden.id)
    end
  end
end
