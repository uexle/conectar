require "test_helper"

class PlansControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    get plan_url

    assert_redirected_to login_url
  end

  test "shows the free plan when signed in" do
    sign_in_as platform_users(:one)
    get plan_url

    assert_response :success
    assert_select "title", text: "Plan · conectar"
    assert_select "h1", text: "Plan"
    assert_select "li", text: "5 projects"
    assert_select ".drawer-side a[href=?][aria-current=page]", plan_path, text: /Plan/
    assert_select ".drawer-side a[href=?][aria-current=page]", dashboard_path, false
    assert_select ".breadcrumbs a[href=?]", dashboard_path, text: /Organization/
    assert_select ".breadcrumbs", text: /Plan/
    assert_select "input[name*=slug]", false
    assert_select "a[href*=admin]", false
  end

  test "does not serve the plan on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard/plan"

    assert_response :not_found
  end
end
