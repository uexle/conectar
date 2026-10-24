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

  test "lists seeded projects" do
    sign_in_tenant
    project = seeded_project

    get tenant_projects_url(host: tenant_host)

    assert_response :success
    assert_select "td", text: "Acme"
    assert_select "td", text: project.identifier
    assert_select "tr.group", false
    assert_select "tbody td.sticky.bg-inherit"
    assert_select "tbody [class*='group-hover']", false
    assert_select ".dropdown-end"
    assert_select "footer.items-center"
  end

  test "filters the directory by search" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      Organizations::Project.create!(name: "Shop")
    end

    get tenant_projects_url(host: tenant_host), params: { q: "shop" }

    assert_select "table td", text: "Shop"
    assert_select "table td", text: "Acme", count: 0
  end

  test "creates a named project" do
    sign_in_tenant

    post tenant_projects_url(host: tenant_host),
      params: { organizations_project: { name: "Shop" }, formable_surface: "modal" },
      as: :turbo_stream

    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.find_by!(name: "Shop") }
    assert_match(/\A[a-z0-9]{12}\z/, project.identifier)
    assert_response :success
    assert_equal I18n.t("flash.created"), flash[:notice]
    assert_select "[data-flash=notice]", text: I18n.t("flash.created")
  end


  test "announces the form errors as an alert in the modal and on the page" do
    sign_in_tenant

    post tenant_projects_url(host: tenant_host), params: { organizations_project: { name: "" }, formable_surface: "modal" }
    assert_response :unprocessable_entity
    assert_select "ul[role=alert] li", minimum: 1

    post tenant_projects_url(host: tenant_host), params: { organizations_project: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "ul[role=alert] li", minimum: 1
  end

  test "shows a project record at the numeric id" do
    sign_in_tenant
    project = seeded_project

    get tenant_project_show_url(id: project.id, host: tenant_host)

    assert_response :success
    assert_select "main div.input", text: "Acme"
    assert_select "main div.input", text: project.identifier
  end

  test "updates the project name" do
    sign_in_tenant
    project = seeded_project

    patch tenant_project_show_url(id: project.id, host: tenant_host), params: { organizations_project: { name: "Shop" } }

    assert_redirected_to tenant_project_show_url(id: project.id, host: tenant_host)
    assert_equal I18n.t("flash.updated"), flash[:notice]

    Tenancy::Record.with_tenant("acme") { assert_equal "Shop", project.reload.name }
  end

  test "keeps the last project" do
    sign_in_tenant
    project = seeded_project

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Project.count } } do
      delete tenant_project_show_url(id: project.id, host: tenant_host)
    end

    assert_redirected_to tenant_project_show_url(id: project.id, host: tenant_host)
  end

  test "removes a project when another remains" do
    sign_in_tenant
    extra = Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Shop") }

    delete tenant_project_show_url(id: extra.id, host: tenant_host)

    assert_redirected_to tenant_projects_url(host: tenant_host)
    assert_equal I18n.t("flash.deleted"), flash[:notice]
    Tenancy::Record.with_tenant("acme") { assert_not Organizations::Project.exists?(extra.id) }
  end



  test "hides new at the test plan cap and keeps it on standard" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      4.times { |index| Organizations::Project.create!(name: "Extra #{index}") }
    end

    get tenant_projects_url(host: tenant_host)
    assert_select "button", text: "New", count: 0

    Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")
    get tenant_projects_url(host: tenant_host)
    assert_select "button", text: "New"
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

    get tenant_projects_url(host: tenant_host)
    assert_response :forbidden

    project_id = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first.id }
    get tenant_project_show_url(id: project_id, host: tenant_host)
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
