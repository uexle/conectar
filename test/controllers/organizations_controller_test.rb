require "test_helper"

class OrganizationsControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    get organization_url

    assert_redirected_to login_url
  end

  test "shows the empty environment when signed in" do
    sign_in_as platform_users(:one)
    get organization_url

    assert_response :success
    assert_select "title", text: "Organization · conectar"
    assert_select "h1", false
    assert_select "p", text: "You do not have an environment yet."
    assert_select ".card.card-border.bg-base-200", count: 1
    assert_select "aside a[href=?][aria-current=page]", organization_path, text: /Organization/
    assert_select "aside a[href=?][aria-current=page]", dashboard_path, false
    assert_select ".breadcrumbs a[href=?]", dashboard_path
    assert_select ".breadcrumbs", text: /Organization/
    assert_select ".breadcrumbs svg", count: 1
    assert_select "input[name*=slug]", false
    assert_select "a[href*=admin]", false
  end

  test "does not serve the organization on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard/organization"

    assert_response :not_found
  end
end
