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
    assert_select "turbo-frame#staff-organizations[data-turbo-action=advance]"
    assert_select "#staff-organizations section.card"
    assert_select "header input[name=q]"
    assert_select "button[popovertarget=?]", "staff-organizations-filter"
    assert_select "button[popovertarget=?]", "staff-organizations-sort"
    assert_select "[popover=auto]", count: 2
    assert_select "a", text: /New/, count: 0
    assert_select "table"
    assert_select "thead th", text: "Name"
    assert_select "th[aria-label=?]", "Actions", false
    assert_select "tbody tr", false
    assert_select "footer p", text: "0–0"
    assert_select "footer p", text: "0 results found"
    assert_select "p", text: "Organizations will appear here.", count: 0
    assert_select "aside a[href=?][aria-current=page]", staff_organizations_path
    assert_select "a[href*=signup]", false
    assert_select "a[href*=dashboard]", false
  end

  test "lists every organization from the control plane" do
    sign_in_as platform_users(:staff)
    create_organization("Acme", "acme", platform_users(:one), "success")
    create_organization("Beta", "beta", platform_users(:two), "error")

    get staff_organizations_url

    assert_response :success
    assert_select "td", text: "Acme"
    assert_select "td", text: "acme"
    assert_select "td", text: "Ready"
    assert_select "span.badge-success", text: "Ready"
    assert_select "td", text: "One User"
    assert_select "td", text: "Beta"
    assert_select "td", text: "Error"
    assert_select "span.badge-error", text: "Error"
    assert_select "td", text: "Two User"
    assert_select "td", text: "Test", count: 2
    assert_select "span.badge-info", text: "Test", count: 2
    assert_select "footer p", text: "1–2"
    assert_select "footer p", text: "2 results found"
    assert_select "header.bg-neutral"
    assert_select "section.card.bg-base-200"
    assert_select "[class*='outline-base-content/20']"
    assert_select "footer[class*='bg-neutral']", false
    assert_select "tbody tr[class*='color-mix']"

    assert_select "div.min-h-0.flex-1.overflow-auto.bg-base-100"
    assert_select "thead tr.bg-base-200"
    assert_select "thead th[class*='text-base-content']"
    assert_select "table[class*='text-base-content/80']"
    assert_select "main.flex.min-h-0.flex-1.flex-col"
    assert_select "header label.input.bg-base-200.text-base-content"
    assert_select "button[aria-label=?][class*='bg-base-200']", "Filters"
    assert_select "button[aria-label=?][class*='bg-base-200']", "Sort"
    assert_select "ul.dropdown.bg-base-200.text-base-content"
    organization = Platform::Organization.find_by!(slug: "acme")
    assert_select "tr[aria-label=?][tabindex=0][data-listing-row-url-value=?]", "Open", staff_organization_path(organization)
    assert_select "a[aria-label=?]", "Open", count: 0
    assert_select "th[aria-label=?]", "Actions", false
    assert_select "tbody td.sticky", false

    assert_select "a[href*='acme.conectar']", false
  end

  test "filters the directory by search and status" do
    sign_in_as platform_users(:staff)
    create_organization("Acme", "acme", platform_users(:one), "success")
    create_organization("Beta", "beta", platform_users(:two), "error")

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { q: "acme" }
    assert_select "table td", text: "Acme"
    assert_select "table td", text: "Beta", count: 0
    assert_select "a[aria-label=?][href=?]", "Reset", staff_organizations_path

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { filter: "error" }
    assert_select "table td", text: "Beta"
    assert_select "table td", text: "Acme", count: 0
    assert_select "button[popovertarget]", text: /Error/
    assert_select "a[aria-label=?]", "Clear filter"
    assert_select "a[aria-label=?]", "Reset"

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { sort: "name", dir: "desc" }
    assert_select "tbody tr:first-child td", text: "Beta"
    assert_select "tbody tr:last-child td", text: "Acme"
    assert_select "button[popovertarget]", text: /Name/
    assert_select "a[aria-label=?]", "Reset"

    get staff_organizations_url(host: "admin.conectar.localhost"), params: { q: "zzzz" }
    assert_select "table"
    assert_select "tbody tr", false
    assert_select "p", text: "No records match.", count: 0
    assert_select "footer p", text: "0 results found"
  end

  test "shows an organization" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "success")

    get staff_organization_url(organization)

    assert_response :success
    assert_select "title", text: "Organization #{organization.id} · conectar"
    assert_select "main h2", text: "Organization #{organization.id}"
    assert_select "main div.input", text: "acme"
    assert_select "main div.input", text: "Ready"
    assert_select "main div.input", text: "Test"
    assert_select "main div.input", text: "One User"
    assert_select ".breadcrumbs a", text: "Organizations"
    assert_select ".breadcrumbs span", text: "Organization #{organization.id}"
  end

  test "labels the standard plan" do
    sign_in_as platform_users(:staff)
    organization = create_organization("Acme", "acme", platform_users(:one), "success")
    organization.update!(plan: "standard")

    get staff_organization_url(organization)

    assert_select "main div.input", text: "Standard"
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
    Platform::Organization.create!(name:, slug:, created_by:, plan: "test", status:)
  end
end
