require "test_helper"

class StaffOrganizationsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "requires authentication" do
    get staff_organizations_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "shows the empty listing panel when there are no organizations" do
    sign_in_as platform_users(:staff)
    get staff_organizations_url

    assert_response :success
    assert_select "title", text: "Organizations · conectar"
    assert_select "h1", false
    assert_select "#staff-organizations.card.card-border.bg-base-200"
    assert_select "header.bg-base-300 input[name=q]"
    assert_select "summary[aria-label=?]", "Filters"
    assert_select "summary[aria-label=?]", "Sort"
    assert_select "header summary.input", count: 2
    assert_select "a", text: /New/, count: 0
    assert_select "a[aria-label=?]", "Clear filter", count: 0
    assert_select "p", text: "Organizations will appear here."
    assert_select "table", false
    assert_select "nav[aria-label=?]", "Pagination", false
    assert_select "aside a[href=?][aria-current=page]", staff_organizations_path, text: /Organizations/
    assert_select "form[action=?] button[aria-label=?]", staff_logout_path, "Log out"
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
    assert_select "a[href*=admin]", false
  end

  test "lists every organization from the control plane" do
    sign_in_as platform_users(:staff)
    create_organization("Acme", "acme", platform_users(:one), "success")
    create_organization("Beta", "beta", platform_users(:two), "error")

    get staff_organizations_url

    assert_response :success
    assert_select "p", text: "Organizations will appear here.", count: 0
    assert_select "#staff-organizations.card.card-border.bg-base-200"
    assert_select "header.bg-base-300"
    assert_select "table.table"
    assert_select "td", text: "Acme"
    assert_select "td", text: "acme"
    assert_select "td", text: "Ready"
    assert_select "td", text: "One User"
    assert_select "td", text: "Beta"
    assert_select "td", text: "Error"
    assert_select "td", text: "Two User"
    assert_select "td", text: "Free", count: 2
    assert_select "footer.bg-base-300 p", text: "1–2 of 2"
    assert_select "nav[aria-label=?]", "Pagination"
    assert_select "header summary.input", count: 2
    assert_select "header summary.bg-base-content", count: 0
    assert_select "a[aria-label=?]", "Clear filter", count: 0
    assert_select "header summary", text: /Error/, count: 0
    assert_select "header summary", text: /Name/, count: 0
    assert_select "a[aria-label=?]", "View", count: 0
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
    assert_select "a[href*='acme.conectar']", false
  end

  test "filters the directory by search and status" do
    sign_in_as platform_users(:staff)
    create_organization("Acme", "acme", platform_users(:one), "success")
    create_organization("Beta", "beta", platform_users(:two), "error")

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { q: "acme" }
    assert_select "table td", text: "Acme"
    assert_select "table td", text: "Beta", count: 0

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { filter: "error" }
    assert_select "table td", text: "Beta"
    assert_select "table td", text: "Acme", count: 0
    assert_select "header summary.bg-base-content", text: /Error/
    assert_select "a[aria-label=?]", "Clear filter"
    assert_select "p", text: "Organizations will appear here.", count: 0

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { sort: "name", dir: "desc" }
    assert_select "tbody tr:first-child td", text: "Beta"
    assert_select "tbody tr:last-child td", text: "Acme"
    assert_select "header summary.bg-base-content", text: /Name/

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { q: "zzzz" }
    assert_select "p", text: "No records match."
    assert_select "table", false
  end

  test "rejects a signed-in portal user" do
    sign_in_as platform_users(:one)
    get staff_organizations_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "does not serve organizations on the apex" do
    get "http://conectar.localhost/organizations"

    assert_response :not_found
  end

  test "does not serve organizations on a tenant host" do
    get "http://acme.conectar.localhost/organizations"

    assert_response :not_found
  end

  private
  def create_organization(name, slug, created_by, status)
    Platform::Organization.create!(name:, slug:, created_by:, plan: "free", status:)
  end
end
