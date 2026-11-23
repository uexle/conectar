require "test_helper"

class Tenant::ProjectsControllerTest < ActionDispatch::IntegrationTest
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
    assert_select "li[data-record-id] a", text: "Acme"
    assert_select "li[data-record-id]", text: /#{project.identifier}/
    assert_select "li[data-record-id]", text: /Current/
    assert_select "#new-project button[data-command='New project'][aria-keyshortcuts=N]", count: 1
    assert_select "#record_panel"
  end

  test "the plan cap disables New project and its command" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      (Organizations::Project::PLAN_LIMIT - Organizations::Project.count).times do |index|
        Organizations::Project.create!(name: "Project #{index}")
      end
    end

    get tenant_projects_url(host: tenant_host)

    assert_select "button[disabled]", text: "New project"
    assert_select "[data-command='New project'], [aria-keyshortcuts=N]", count: 0
  end

  test "filters the directory by search" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      Organizations::Project.create!(name: "Shop")
    end

    get tenant_projects_url(host: tenant_host), params: { q: "shop" }

    assert_select "li[data-record-id] a", text: "Shop"
    assert_select "li[data-record-id] a", text: "Acme", count: 0
  end

  test "creates a named project" do
    sign_in_tenant

    post tenant_projects_url(host: tenant_host),
      params: { organizations_project: { name: "Shop" } },
      as: :turbo_stream

    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.find_by!(name: "Shop") }
    assert_match(/\A[a-z0-9]{12}\z/, project.identifier)
    assert_redirected_to tenant_projects_url(host: tenant_host, record: project.id)
    assert_equal I18n.t("flash.created"), flash[:notice]
  end


  test "marks the invalid field when creating a project fails" do
    sign_in_tenant

    post tenant_projects_url(host: tenant_host), params: { organizations_project: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "#new-project [aria-invalid=true]"
  end

  test "shows a project record at the numeric id" do
    sign_in_tenant
    project = seeded_project

    get tenant_project_show_url(id: project.id, host: tenant_host)

    assert_response :success
    assert_select "#edit-project button[data-command=Edit][aria-keyshortcuts=E]", count: 1
    assert_select "aside kbd", text: "E"
    assert_select "input[value=Acme]"
    assert_select "input[readonly][value=?]", project.identifier
  end

  test "updates the project name" do
    sign_in_tenant
    project = seeded_project

    get tenant_project_show_url(id: project.id, section: "groups", host: tenant_host)
    assert_select "#edit-project-form input[name=surface][value=page]"
    assert_select "#edit-project-form input[name=section][value=groups]"

    patch tenant_project_show_url(id: project.id, host: tenant_host), params: { section: "groups", organizations_project: { name: "Shop" } }

    assert_redirected_to tenant_project_show_url(id: project.id, section: "groups", host: tenant_host)
    assert_equal I18n.t("flash.updated"), flash[:notice]

    Tenancy::Record.with_tenant("acme") { assert_equal "Shop", project.reload.name }
  end

  test "keeps the last project" do
    sign_in_tenant
    project = seeded_project

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Project.count } } do
      delete tenant_project_show_url(id: project.id, host: tenant_host), params: { confirmation: project.name }
    end

    assert_redirected_to tenant_project_show_url(id: project.id, host: tenant_host)
  end

  test "removes a project when another remains" do
    sign_in_tenant
    extra = Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Shop") }

    delete tenant_project_show_url(id: extra.id, host: tenant_host), params: { confirmation: extra.name }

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
    assert_select "button[disabled]", text: "New project"

    Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")
    get tenant_projects_url(host: tenant_host)
    assert_select "button:not([disabled])", text: "New project"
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
    post tenant_projects_url(host: tenant_host), params: { organizations_project: { name: "Shop" } }
    assert_response :forbidden
    delete tenant_project_show_url(id: project_id, host: tenant_host)
    assert_response :forbidden
  end

  test "requires the exact name before deleting and ignores identifier updates" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Shop") }
    delete tenant_project_show_url(id: project.id, host: tenant_host), params: { confirmation: "Wrong" }
    Tenancy::Record.with_tenant("acme") { assert Organizations::Project.exists?(project.id) }
    patch tenant_project_show_url(id: project.id, host: tenant_host), params: { organizations_project: { name: "Renamed", identifier: "forgedvalue1" } }
    Tenancy::Record.with_tenant("acme") { assert_equal project.identifier, project.reload.identifier }
  end

  test "server rejects creation above the cap and invalid updates preserve panel context" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") { 4.times { |i| Organizations::Project.create!(name: "Extra #{i}") } }
    post tenant_projects_url(host: tenant_host), params: { organizations_project: { name: "Overflow" } }
    assert_response :unprocessable_entity
    assert_select "#new-project input[value=Overflow]"
    assert_select "#new-project", text: /plan/
    project = seeded_project
    patch tenant_project_show_url(id: project.id, host: tenant_host), params: { surface: "panel", q: "Acme", organizations_project: { name: "" } }
    assert_response :unprocessable_entity
    assert_select "#record_panel #edit-project[data-ui--dialog-open-value=true] input[aria-invalid=true]"
    assert_select "#record_panel input[name=q][value=Acme]"
  end

  test "read-only actor sees only authorized projects tables and groups and cannot mutate" do
    allowed, hidden = Tenancy::Record.with_tenant("acme") do
      allowed = Organizations::Project.order(:id).first
      hidden = Organizations::Project.create!(name: "Secret project")
      allowed.models.create!(name: "Secret table", identifier: "secret")
      user = Organizations::User.create!(first_name: "Read", last_name: "Only", email: "reader@example.com", password: "password")
      role = Organizations::Role.create!(name: "Project reader")
      role.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Readers")
      group.group_roles.create!(role:)
      user.memberships.create!(group:)
      [ allowed, hidden ]
    end
    post tenant_login_url(host: tenant_host), params: { email: "reader@example.com", password: "password" }
    get tenant_projects_url(host: tenant_host, record: allowed.id)
    assert_response :success
    assert_select "#new-project, [data-command='New project'], [aria-keyshortcuts=N]", false
    assert_select "li[data-record-id]", text: /Secret table/, count: 0
    assert_select "#record_panel", text: /Owners/, count: 0
    assert_select "#record_panel input[name='organizations_project[name]']", false
    assert_select "#edit-project", false
    patch tenant_project_show_url(id: allowed.id, host: tenant_host), params: { organizations_project: { name: "Forged" } }
    assert_response :forbidden
    delete tenant_project_show_url(id: hidden.id, host: tenant_host), params: { confirmation: hidden.name }
    assert_response :forbidden
  end

  test "a forged panel selection does not disclose the unavailable record" do
    sign_in_tenant
    get tenant_projects_url(host: tenant_host), params: { record: 999999 }
    assert_response :success
    assert_select "#record_panel", text: /Project unavailable/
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
