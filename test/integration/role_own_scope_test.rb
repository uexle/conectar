require "test_helper"

# Gate of the roles matrix: after saving "Edits their own" in the editor, the group's user lists
# only the records they created.
class RoleOwnScopeTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  HOST = "acme.conectar.localhost"

  setup do
    provision_organization(platform_users(:one), "acme")
    host! HOST
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "a role saved as edits their own lets the member list only what they created" do
    project, role, email = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes", owned: true)
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      role = Organizations::Role.create!(name: "Clerk")
      group = Organizations::Group.create!(name: "Clerks")
      group.group_roles.create!(role: role)
      user = Organizations::User.create!(first_name: "Cle", last_name: "Rk", email: "clerk@example.com", password: "password", skip_default_group: true)
      user.memberships.create!(group: group)
      [ project.identifier, role, user.email ]
    end

    post tenant_login_url(host: HOST), params: { email: platform_users(:one).email, password: "password" }
    patch tenant_role_url(id: role.id, host: HOST), params: { organizations_role: { name: "Clerk" }, permissions: { project => {
      "notes" => { actions: %w[read create update delete], scope: "own" } } } }
    assert_redirected_to tenant_role_url(id: role.id, host: HOST)
    rows = Tenancy::Record.with_tenant("acme") { role.reload.permissions.pluck(:project, :resource, :action, :scope) }
    assert_equal [ [ project, "notes", "manage", "own" ] ], rows
    events = Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.where(action: "role.permissions_replaced").count }
    assert_equal 1, events

    Tenancy::Record.with_tenant("acme") do
      entry = Organizations::Model::Entry.for(Organizations::Model.find_by!(identifier: "notes"))
      entry.create!(title: "Mine", owned_by: Organizations::User.find_by!(email: email))
      entry.create!(title: "Theirs", owned_by: Organizations::User.order(:id).first)
    end

    delete tenant_logout_url(host: HOST)
    post tenant_login_url(host: HOST), params: { email: email, password: "password" }
    get tenant_records_url(project, "notes", host: HOST)
    assert_response :success
    assert_includes response.body, "Mine"
    assert_not_includes response.body, "Theirs"
  end
end
