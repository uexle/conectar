require "test_helper"

class TenantProjectHomesControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "requires authentication" do
    get tenant_project_url(seeded_project)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "shows the project home and remembers the context" do
    sign_in_tenant
    project = seeded_project

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "title", text: "Acme · conectar"
    assert_select "h2", text: "Acme"
    assert_select "p", text: "No published models yet."
    assert_select "main a[href=?]", tenant_models_path(project), text: /Models/
    assert_select "aside a[href=?][aria-current=page]", tenant_project_path(project), text: /Home/
    assert_select "aside button[data-sidebar-target=projectTrigger][popovertarget=?]", "chrome-project-menu"
    assert_select "#chrome-project-trigger span", text: "Acme"
    assert_select "#chrome-project-menu a", text: "Acme"
    assert cookies[:project_identifier]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "lists published models the user can read" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
    end

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "main a[href=?]", tenant_records_path(project, "notes"), text: "Note"
    assert_select "p", text: "No published models yet.", count: 0
    assert_select "main a[href=?]", tenant_models_path(project), text: /Models/
  end

  test "shows draft count when the user can read schema" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      project.models.create!(name: "Draft", identifier: "drafts")
    end

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "p", text: "No published models yet."
    assert_select "main a[href=?]", tenant_models_path(project), text: /Models/
    assert_select "main", text: /1 draft/
  end

  test "hides open models when the user cannot read schema" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Schema writer")
      role.permissions.create!(project: project.identifier, resource: "schema", action: "create", scope: "all")
      group = Organizations::Group.create!(name: "Schema writers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "writer@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
    end

    post tenant_login_url(host: tenant_host), params: { email: "writer@example.com", password: "password" }
    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "p", text: "No published models yet."
    assert_select "main a[href=?]", tenant_models_path(project), count: 0
  end

  test "lists recently opened menus and omits records" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
    end

    get tenant_projects_url(host: tenant_host)
    get tenant_account_url(host: tenant_host)
    get tenant_models_url(project, host: tenant_host)
    get tenant_records_url(project, "notes", host: tenant_host)
    note = Tenancy::Record.with_tenant("acme") do
      Organizations::Model::Entry.for(project.models.find_by!(identifier: "notes")).create!(title: "Hello")
    end
    get tenant_record_url(project, "notes", note, host: tenant_host)
    get new_tenant_record_url(project, "notes", host: tenant_host)
    get tenant_users_url(host: tenant_host)
    get tenant_groups_url(host: tenant_host)
    get tenant_roles_url(host: tenant_host)
    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "main nav[aria-label=Recent] a", count: 5
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_records_path(project, "notes"), text: "Note"
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_record_path(project, "notes", note), count: 0
    assert_select "main nav[aria-label=Recent] a[href=?]", new_tenant_record_path(project, "notes"), count: 0
    assert_select "#chrome-nav-items[data-turbo-prefetch=false]"
    assert_select "main nav[aria-label=Recent][data-turbo-prefetch=false]"
    assert_select "main ul[data-turbo-prefetch=false] a[href=?]", tenant_records_path(project, "notes")
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "does not remember a prefetch as a recent menu" do
    sign_in_tenant
    project = seeded_project

    get tenant_account_url(host: tenant_host), headers: { "X-Sec-Purpose" => "prefetch" }
    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_account_path, count: 0
  end

  test "returns not found for an unknown identifier" do
    sign_in_tenant

    get tenant_project_url("a" * 12, host: tenant_host)
    assert_response :not_found
  end

  test "forbids a member without access to the project" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end

    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    get tenant_project_url(project, host: tenant_host)

    assert_response :forbidden
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end
end
