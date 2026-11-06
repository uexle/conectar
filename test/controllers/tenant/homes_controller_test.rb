require "test_helper"

class Tenant::HomesControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! "acme.conectar.localhost"
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "requires authentication" do
    get tenant_root_url

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
  end

  test "redirects to the current project when signed in, in the legacy chrome" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }
    follow_redirect!
    project = seeded_project

    assert_redirected_to tenant_project_url(project, host: "acme.conectar.localhost")
    with_new_interface(false) { follow_redirect! }

    assert_response :success
    assert_select "main h1", text: "Acme"
    assert_select "aside a[href=?][aria-current=page]", tenant_project_path(project), text: /Home/
    assert_select "aside a[href=?]", tenant_projects_path, text: /Projects/
    assert_select "aside a[href=?]", tenant_account_path, text: /Account/
    assert_select "aside button[data-sidebar-target=projectTrigger][popovertarget=?]", "chrome-project-menu"
    assert_select "aside button[data-action='sidebar#openProject'][aria-label=?]", "Project"
    assert_select "aside button[data-action='sidebar#openProject'][popovertarget]", count: 0
    assert_select "#chrome-project-menu.max-h-60.overflow-y-auto"
    assert_select "#chrome-project-menu a", text: "Acme"
    assert_select "aside .chrome-folder-open"
    assert_select "aside select[name=project]", false
    assert_select "aside a[href=?]", organization_path, false
    assert_select "aside a#chrome-sidebar-lockup[href=?]", tenant_project_path(project)
    assert_select "form[action=?] button[aria-label=?]", tenant_logout_path, "Log out"
    assert_select "aside p", text: "Owner"
    assert_select ".breadcrumbs", text: /Home/
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
    assert_select "[data-controller=sidebar]"
  end

  test "renders the new shell instead of the chrome by default" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }
    project = seeded_project
    extra = Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Shop") }

    get tenant_project_url(project, host: "acme.conectar.localhost")

    assert_response :success
    assert_select "aside#app-shell-sidebar[data-collapsed=false] nav a[href=?][aria-current=page]", tenant_project_path(project), text: /Home/
    assert_select "aside nav a[href=?]", tenant_projects_path, text: /Projects/
    assert_select "aside nav a[data-nav-key=access][href=?]", tenant_users_path, text: /People and access/
    assert_equal %w[ home projects models access activity settings ], css_select("aside#app-shell-sidebar nav a[data-nav-key]").map { |link| link["data-nav-key"] }
    assert_equal %w[ Tables Team Configuration ], css_select("aside#app-shell-sidebar nav p").map(&:text)
    assert_select "aside [role=menu][aria-label=Project] a[href=?][aria-current=true]", tenant_project_path(project), text: "Acme"
    assert_select "aside [role=menu][aria-label=Project] a[href=?]", tenant_project_path(extra), text: "Shop"
    assert_select "aside [role=menu][aria-label=Account] form[action=?]", tenant_logout_path
    assert_select "aside button", text: /Owner/
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Home"
    assert_select "main#main"
    assert_select "#chrome-sidebar", false
    assert_select "[data-controller=sidebar]", false
  end

  test "keeps the current chrome with the legacy flag" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }

    with_new_interface(false) { get tenant_project_url(seeded_project, host: "acme.conectar.localhost") }

    assert_select "#chrome-sidebar"
    assert_select "#app-shell-sidebar", false
  end

  test "the new shell starts in the rail when the cookie says so" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }
    cookies[:chrome_collapsed] = "1"

    get tenant_project_url(seeded_project, host: "acme.conectar.localhost")

    assert_select "aside#app-shell-sidebar[data-collapsed=true]"
    assert_select "aside button[aria-expanded=false][aria-label=?]", "Expand sidebar"
  end

  test "the new shell hides what the person cannot read and drops the switcher without a project" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url, params: { email: "member@example.com", password: "password" }

    get tenant_root_url(host: "acme.conectar.localhost")

    assert_response :success
    assert_select "aside nav a[data-nav-key=account]", false
    assert_select "aside a[href=?]", tenant_account_path, text: "Account"
    assert_select "aside nav a[data-nav-key=users]", false
    assert_select "aside nav a[data-nav-key=projects]", false
    assert_select "aside [aria-label=Project]", false
    assert_select "aside button", text: /Member/
  end

  test "does not list other projects on the project home" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }
    extra = Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Shop") }

    get tenant_root_url(host: "acme.conectar.localhost")
    follow_redirect!

    assert_response :success
    assert_select "main h1", text: "Acme"
    assert_select "main a[href=?]", tenant_project_path(extra), count: 0
  end

  test "tells a member without a project that they cannot continue" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url, params: { email: "member@example.com", password: "password" }
    follow_redirect!

    assert_response :success
    assert_select "aside button[aria-haspopup=menu]", text: /Member/
    assert_select "aside button[aria-haspopup=menu]", text: /User/, count: 0
    assert_select "main h1", text: "Welcome, Mem"
    assert_select "p", text: "You do not have access to a project yet."
    assert_select "main a", text: "Open Projects", count: 0
    assert_select "main nav", count: 0
  end

  test "shows Member caption for a user only in a custom group" do
    Tenancy::Record.with_tenant("acme") do
      group = Organizations::Group.create!(name: "Custom")
      user = Organizations::User.create!(
        first_name: "Cust", last_name: "Om", email: "custom@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
    end
    post tenant_login_url, params: { email: "custom@example.com", password: "password" }
    follow_redirect!

    assert_response :success
    assert_select "aside button[aria-haspopup=menu]", text: /Member/
    assert_select "aside button[aria-haspopup=menu]", text: /User/, count: 0
    assert_select "aside button[aria-haspopup=menu]", text: /Owner/, count: 0
  end

  test "points a projects reader without a current project to the listing" do
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Projects reader")
      role.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Projects readers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "reader@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
    end
    post tenant_login_url, params: { email: "reader@example.com", password: "password" }
    follow_redirect!

    assert_response :success
    assert_select "p", text: "Open a project to continue."
    assert_select "main a[href=?]", tenant_projects_path, text: "Open Projects"
  end

  test "shows recently opened menus for a member without a project" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url, params: { email: "member@example.com", password: "password" }
    cookies[:recent_nav] = %w[account groups users].to_json
    get tenant_root_url(host: "acme.conectar.localhost")

    assert_response :success
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_account_path, text: "Account"
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_groups_path, text: "Groups"
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_users_path, count: 0
  end

  test "shows a recent area of the new shell through its first readable screen" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }
    cookies[:recent_nav] = %w[access activity].to_json
    get tenant_root_url(host: "acme.conectar.localhost")
    follow_redirect!

    assert_response :success
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_users_path, text: "People and access"
    assert_select "main nav[aria-label=Recent] a[href=?]", tenant_audit_events_path, text: "Activity"
  end

  test "does not accept a portal session on the tenant host" do
    host! "conectar.localhost"
    sign_in_as platform_users(:one)

    get tenant_root_url(host: "acme.conectar.localhost")

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
  end

  private
  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end
end
