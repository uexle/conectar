require "test_helper"

class Tenant::ProjectHomesControllerTest < ActionDispatch::IntegrationTest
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
    assert_select "main h1", text: "Acme"
    assert_select "p", text: "No published tables yet."
    assert_select "main a[href=?]", tenant_models_path(project), text: "Tables"
    assert_select "aside a[href=?][aria-current=page]", tenant_project_path(project), text: /Home/
    assert_select "aside button[aria-haspopup=menu]", text: /Acme/
    assert_select "aside [role=menu][aria-label=Project] a[aria-current=true]", text: "Acme"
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
    assert_select "p", text: "No published tables yet.", count: 0
    assert_select "main a[href=?]", tenant_models_path(project), text: "Tables"
  end

  test "shows draft count when the user can read schema" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      project.models.create!(name: "Draft", identifier: "drafts")
    end

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "p", text: "No published tables yet."
    assert_select "main a[href=?]", tenant_models_path(project), text: "Tables"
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
    assert_select "p", text: "No published tables yet."
    assert_select "main a[href=?]", tenant_models_path(project), count: 0
  end

  test "lists recently opened menus from the cookie and omits records" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Note", identifier: "notes")
      record.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert record.publish_later
      record.apply_publication!
      record
    end
    note = Tenancy::Record.with_tenant("acme") do
      Organizations::Model::Entry.for(model).create!(title: "Hello")
    end
    cookies[:recent_nav] = [
      "model_#{model.id}", "roles", "groups", "users", "account", "projects"
    ].to_json

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "main nav[aria-label=Recent] a", count: 5
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_records_path(project, "notes"), text: "Note"
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_record_path(project, "notes", note), count: 0
    assert_select "main nav[aria-label=Recent] a[href=?]", new_tenant_record_path(project, "notes"), count: 0
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_projects_path, count: 0
    assert_select "aside [role=menu][aria-label=Account] a[href=?]", tenant_account_path
  end

  test "does not record recents from a GET" do
    sign_in_tenant

    get tenant_account_url(host: tenant_host)
    get tenant_project_url(seeded_project, host: tenant_host)

    assert_response :success
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_account_path, count: 0
  end

  test "returns not found for an unknown identifier" do
    sign_in_tenant

    get tenant_project_url("a" * 12, host: tenant_host)
    assert_response :not_found
    assert_select "title", text: "Page not found · conectar"
    assert_select "aside#app-shell-sidebar"
    assert_select "nav[aria-label=Breadcrumb] li", count: 1
    assert_select "nav[aria-label=Breadcrumb] [aria-current=page]", text: "Page not found"
    assert_select "main h1", text: "Page not found"
    assert_select "main p kbd", text: "⌘K"
    assert_select "main a[href=?]", tenant_project_path(seeded_project), text: "Back to start"

    get tenant_project_url("a" * 12, host: tenant_host, format: :json)
    assert_response :not_found
    assert_empty response.body

    get tenant_project_url("a" * 12, host: tenant_host, format: :html), headers: { "Accept" => "application/json" }
    assert_response :not_found
    assert_select "main h1", text: "Page not found"
  end

  test "forbids a member without access to the project" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end

    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    with_new_interface(false) { get tenant_project_url(project, host: tenant_host) }

    assert_response :forbidden
    assert_select "aside#chrome-sidebar"
    assert_select "main h1", text: "You don't have access to this page"
    assert_select "main a[href=?]", tenant_root_path, text: "Back to start"

    get tenant_project_url(project, host: tenant_host)
    assert_response :forbidden
    assert_select "nav[aria-label=Breadcrumb] [aria-current=page]", text: "You don't have access to this page"
    assert_select "nav[aria-label=Breadcrumb]", text: /Home/, count: 0
    assert_select "main#main h1", text: "You don't have access to this page"
    assert_select "main main", count: 0
    assert_select "main#main a", text: "Back to start"
    assert_select "main#main a[href=?]", tenant_account_path, text: "See your groups"
    assert_select "main#main p", text: /Your access in Acme does not include this page/
  end

  test "in the legacy chrome, puts every item but Home and Projects in a collapsible section" do
    with_new_interface(false) do
      sign_in_tenant
      project = seeded_project

      get tenant_project_url(project, host: tenant_host)

      assert_response :success
      %w[ models access activity settings ].each do |section|
        assert_select "aside button[aria-expanded=true][data-section=?]", section, count: 1
        assert_select "aside li[data-section-rail=?] button[aria-haspopup=menu][aria-expanded=false][data-rail-flyout=?]", section, "chrome-flyout-#{section}"
        assert_select "#chrome-flyout-#{section}[popover=manual][role=menu]"
      end
      assert_select "aside li.menu-title", false
      assert_select "aside li[data-section][hidden]", false
      assert_select "aside li[role=separator][data-section-part]", count: 4
      assert_select "aside li[data-key=home]:not([data-section])"
      assert_select "aside li[data-key=projects]:not([data-section])"
      assert_select "aside li[data-section=models] a[href=?]", tenant_models_path(project)
      %w[ users groups roles ].each { |key| assert_select "aside li[data-section=access][data-key=?]", key }
      assert_select "aside li[data-section=activity][data-key=emails]"
      assert_select "aside li[data-section=settings][data-key=settings]"
      assert_select "aside li[data-section=settings][data-key=account]"
    end
  end

  test "the legacy rail has one menu per section and only a name for the loose icons" do
    with_new_interface(false) do
      sign_in_tenant
      project = seeded_project

      get tenant_project_url(project, host: tenant_host)

      assert_select "#chrome-flyout-access a[role=menuitem]", count: 3
      assert_select "#chrome-flyout-access a[href=?]", tenant_users_path, text: "Users"
      assert_select "#chrome-flyout-access p", text: "Access"
      assert_select "#chrome-flyout-models a[href=?]", tenant_models_path(project)
      assert_select "#chrome-flyout-models a[aria-current=page]", false
      assert_select "#chrome-rail-label[popover=manual][role=tooltip]"
      assert_select "aside li[data-key=home] a[data-rail-label=Home][aria-label=Home]"
      assert_select "aside li[data-key=projects] a[data-rail-label=Projects][aria-label=Projects]"
      assert_select "aside button[data-rail-label=?]", "Search"
      assert_select "aside button[data-rail-label=?]", "Open sidebar"
      assert_select "aside button[data-rail-label=?]", "Project"
      assert_select "aside button[data-rail-label=?]", "Log out"
      assert_select "aside .tooltip", false
      assert_select "aside [data-tip]", false
    end
  end

  test "the legacy rail trigger of the section that holds the current page is active" do
    with_new_interface(false) do
      sign_in_tenant
      project = seeded_project

      get tenant_models_url(project, host: tenant_host)

      assert_select "aside li[data-section-rail=models] button.btn-active"
      assert_select "aside li[data-section-rail=access] button.btn-active", false
      assert_select "#chrome-flyout-models a[aria-current=page][href=?]", tenant_models_path(project)
    end
  end

  test "the legacy chrome renders a closed section from the cookie and opens it for the active item" do
    with_new_interface(false) do
      sign_in_tenant
      project = seeded_project
      cookies[:chrome_nav_sections] = { models: false }.to_json

      get tenant_project_url(project, host: tenant_host)

      assert_select "aside button[aria-expanded=false][data-section=models]", count: 1
      assert_select "aside li[data-section=models][hidden]", count: 1
      assert_select "aside li[data-section-rail=models] button[data-rail-flyout]"
      assert_select "aside li[data-section=access] a[href=?]", tenant_users_path
      assert_select "aside button[aria-expanded=true][data-section=access]", count: 1

      get tenant_models_url(project, host: tenant_host)

      assert_select "aside button[aria-expanded=true][data-section=models]", count: 1
      assert_select "aside li[data-section=models][hidden]", false
      assert_select "aside a[href=?][aria-current=page]", tenant_models_path(project)
      assert_equal({ models: false }.to_json, cookies[:chrome_nav_sections])
    end
  end

  test "the legacy chrome survives a corrupted sections cookie" do
    with_new_interface(false) do
      sign_in_tenant
      cookies[:chrome_nav_sections] = "{"

      get tenant_project_url(seeded_project, host: tenant_host)

      assert_response :success
      assert_select "aside button[aria-expanded=true][data-section=models]", count: 1
    end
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
