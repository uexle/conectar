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
    assert_select "title", text: "Subscription · conectar"
    assert_select "h1", false
    assert_select "li", text: "5 projects"
    assert_select ".card.card-border.bg-base-200", count: 1
    assert_select "aside a[href=?][aria-current=page]", plan_path, text: /Subscription/
    assert_select "aside a[href=?][aria-current=page]", dashboard_path, false
    assert_select ".breadcrumbs a[href=?]", dashboard_path
    assert_select ".breadcrumbs", text: /Subscription/
    assert_select ".breadcrumbs", text: /Organization/, count: 0
    assert_select ".breadcrumbs svg", count: 1
    assert_select "input[name*=slug]", false
    assert_select "a[href*=admin]", false
  end

  test "does not serve the plan on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard/plan"

    assert_response :not_found
  end
end
