require "test_helper"

class TenantProjectsControllerTest < ActionDispatch::IntegrationTest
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
    get tenant_projects_url

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "lists seeded projects through the listing panel" do
    sign_in_tenant
    project = seeded_project

    get tenant_projects_url(host: tenant_host)

    assert_response :success
    assert_select "title", text: "Projects · conectar"
    assert_select "turbo-frame#tenant-projects[data-turbo-action=advance]"
    assert_select "header input[name=q]"
    assert_select "button[data-action=?]", "dialog#openCreate", text: /New/
    assert_select "td", text: "Acme"
    assert_select "td", text: project.identifier
    assert_select "thead th.font-medium", text: "Name"
    assert_select "a[aria-label=?][href=?]", "Open", tenant_project_show_path(id: project.id)
    assert_select "a[aria-label=?][href=?]", "Edit", edit_tenant_project_path(id: project.id)
    assert_select "button[aria-label=?]", "Delete"
    assert_select "tr[data-controller=listing-row][data-listing-row-url-value=?]", tenant_project_show_path(id: project.id)

    assert_select "aside a[href=?][aria-current=page]", tenant_projects_path, text: /Projects/
    assert_select "aside button[data-sidebar-target=projectTrigger][popovertarget=?]", "chrome-project-menu"
    assert_select "aside option[selected]", false
    assert_select "header.bg-neutral"
    assert_select "section.card.bg-base-200"
    assert_select "header label.input.bg-base-200.text-base-content"
    assert_select "main.flex.min-h-0.flex-1.flex-col"
    assert_select "template[data-dialog-target=createTemplate]"
    assert_select "turbo-frame#tenant-projects-form"
  end

  test "filters the directory by search" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      Organizations::Project.create!(name: "Shop")
    end

    get tenant_projects_url(host: tenant_host), params: { q: "shop" }

    assert_select "table td", text: "Shop"
    assert_select "table td", text: "Acme", count: 0
    assert_select "a[aria-label=?][href=?]", "Reset", tenant_projects_path

    get tenant_projects_url(host: tenant_host), params: { q: "zzzz" }
    assert_select "table"
    assert_select "tbody tr", false
    assert_select "p", text: "No records match.", count: 0
    assert_select "footer p", text: "0 results found"
  end

  test "creates a named project from the modal" do
    sign_in_tenant

    post tenant_projects_url(host: tenant_host),
      params: { organizations_project: { name: "Shop" }, formable_surface: "modal" },
      as: :turbo_stream

    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.find_by!(name: "Shop") }
    assert_match(/\A[a-z0-9]{12}\z/, project.identifier)
    assert_response :success
    assert_match(/turbo-stream/, response.media_type)
    assert_match(/tenant-projects/, response.body)
  end

  test "shows a project record at the numeric id" do
    sign_in_tenant
    project = seeded_project

    get tenant_project_show_url(id: project.id, host: tenant_host)

    assert_response :success
    assert_select "title", text: "Project #{project.id} · conectar"
    assert_select "main h2", text: "Project #{project.id}"
    assert_select "main span.label", text: "Name"
    assert_select "main div.input", text: "Acme"
    assert_select "main div.input", text: project.identifier
    assert_select ".breadcrumbs a", text: "Projects"
    assert_select ".breadcrumbs span", text: "Project #{project.id}"
    assert_select "a[href=?]", edit_tenant_project_path(id: project.id), text: "Edit"
    assert_select "button", text: "Delete"

    assert_select "aside a[href=?][aria-current=page]", tenant_projects_path, text: /Projects/
  end

  test "edits the project name on the page" do
    sign_in_tenant
    project = seeded_project

    get edit_tenant_project_url(id: project.id, host: tenant_host)

    assert_response :success
    assert_select "title", text: "Project #{project.id} · conectar"
    assert_select "main h2", text: "Project #{project.id}"
    assert_select ".breadcrumbs a", text: "Projects"
    assert_select ".breadcrumbs a", text: "Project #{project.id}"
    assert_select ".breadcrumbs span", text: "Edit"
    assert_select "form[action=?]", tenant_project_show_path(id: project.id)
    assert_select "input[name=?]", "organizations_project[name]"
  end

  test "loads the edit form in the listing modal frame" do
    sign_in_tenant
    project = seeded_project

    get edit_tenant_project_url(id: project.id, host: tenant_host),
      headers: { "Turbo-Frame" => "tenant-projects-form" }

    assert_response :success
    assert_select "turbo-frame#tenant-projects-form"
    assert_select "input[name=?]", "organizations_project[name]"
    assert_select "input[name=formable_surface][value=modal]"
  end

  test "updates the project name" do
    sign_in_tenant
    project = seeded_project

    patch tenant_project_show_url(id: project.id, host: tenant_host), params: { organizations_project: { name: "Shop" } }

    assert_redirected_to tenant_project_show_url(id: project.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_equal "Shop", project.reload.name }
  end

  test "updates the project name from the modal" do
    sign_in_tenant
    project = seeded_project

    patch tenant_project_show_url(id: project.id, host: tenant_host),
      params: { organizations_project: { name: "Shop" }, formable_surface: "modal" },
      as: :turbo_stream

    assert_response :success
    assert_match(/turbo-stream/, response.media_type)
    Tenancy::Record.with_tenant("acme") { assert_equal "Shop", project.reload.name }
  end

  test "keeps the last project" do
    sign_in_tenant
    project = seeded_project

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Project.count } } do
      delete tenant_project_show_url(id: project.id, host: tenant_host)
    end

    assert_redirected_to tenant_project_show_url(id: project.id, host: tenant_host)
    follow_redirect!
    assert_select "[data-flash=alert]", /last project/
  end

  test "removes a project when another remains" do
    sign_in_tenant
    extra = Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Shop") }

    delete tenant_project_show_url(id: extra.id, host: tenant_host)

    assert_redirected_to tenant_projects_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_not Organizations::Project.exists?(extra.id) }
  end

  test "returns not found for an unknown project id" do
    sign_in_tenant

    get tenant_project_show_url(id: 0, host: tenant_host)

    assert_response :not_found
  end

  test "forbids a member without projects permission" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end

    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_root_url(host: tenant_host)
    assert_response :success
    assert_select "aside a[href=?]", tenant_root_path, text: /Home/
    assert_select "aside a[href=?]", tenant_account_path, text: /Account/
    assert_select "aside a[href=?]", tenant_projects_path, count: 0
    assert_select "aside p", text: "Member"

    get tenant_projects_url(host: tenant_host)
    assert_response :forbidden
    assert_select "title", text: "Not allowed · conectar"
    assert_select "p", text: "You do not have access to this page."
    assert_select "aside a[href=?]", tenant_projects_path, count: 0

    project_id = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first.id }
    get tenant_project_show_url(id: project_id, host: tenant_host)
    assert_response :forbidden
    get edit_tenant_project_url(id: project_id, host: tenant_host)
    assert_response :forbidden
    patch tenant_project_show_url(id: project_id, host: tenant_host), params: { organizations_project: { name: "Shop" } }
    assert_response :forbidden
    post tenant_projects_url(host: tenant_host), params: { organizations_project: { name: "Shop" }, formable_surface: "modal" }
    assert_response :forbidden
    delete tenant_project_show_url(id: project_id, host: tenant_host)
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
