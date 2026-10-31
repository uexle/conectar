require "test_helper"

class PlansControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    get plan_url

    assert_redirected_to login_url
  end

  test "shows both free plans when signed in" do
    sign_in_as platform_users(:one)
    get plan_url

    assert_response :success
    assert_select "title", text: "Plans · conectar"
    assert_select "h1", false
    assert_select "h2", text: "Test plan"
    assert_select "h2", text: "Standard plan"
    assert_select "p", text: "Both plans are free."
    assert_select "p", text: "Free", count: 2
    assert_select "dt", text: "Projects"
    assert_select "dd", text: "5"
    assert_select "dd", text: "Unlimited", count: 3
    assert_select "h2[aria-current=true]", text: "Test plan"
    assert_select "span", text: "Current plan"
    assert_select "button#plan-current[disabled]", text: "Current plan"
    assert_select "button#plan-request[disabled]", text: "Request standard plan"
    assert_select "#plan-request-hint", text: "Requests are not available yet."
    assert_select "p", text: "Both plans: files up to 5 MB (PNG, JPEG, WebP, PDF)."
    assert_select "aside a[data-nav-key=plan][href=?][aria-current=page]", plan_path, text: /Plan/
    assert_select "aside a[href=?][aria-current=page]", dashboard_path, false
    assert_select "header nav[aria-label=Breadcrumb] a", false
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Plan"
    assert_select "header nav[aria-label=Breadcrumb]", text: /Environment/, count: 0
    assert_select "aside button[aria-haspopup=menu]", text: /Test/
    assert_select "input[name*=slug]", false
    assert_select "a[href*=admin]", false
  end

  test "translates the plans catalog" do
    sign_in_as platform_users(:one)
    get plan_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "title", text: "Planos · conectar"
    assert_select "h2", text: "Plano teste"
    assert_select "h2", text: "Plano padrão"
    assert_select "span", text: "Plano atual"
    assert_select "#plan-current", text: "Plano atual"
    assert_select "#plan-request", text: "Solicitar plano padrão"
  end

  test "marks the standard plan current when the organization has it" do
    organization = Platform::Organization.create!(
      name: "Acme",
      slug: "acme",
      created_by: platform_users(:one),
      plan: "test",
      status: "success"
    )
    organization.update_column(:plan, "standard")
    sign_in_as platform_users(:one)
    get plan_url

    assert_select "aside button[aria-haspopup=menu]", text: /Standard/
    assert_select "h2[aria-current=true]", text: "Standard plan"
    assert_select "button#plan-current[disabled]", text: "Current plan"
    assert_select "button#plan-request[disabled]", text: "Request test plan"
  end

  test "does not write the plan" do
    organization = Platform::Organization.create!(
      name: "Acme",
      slug: "acme",
      created_by: platform_users(:one),
      plan: "test",
      status: "success"
    )
    sign_in_as platform_users(:one)
    post "/dashboard/plan", params: { plan: "standard" }

    assert_response :not_found
    assert_equal "test", organization.reload.plan
  end

  test "does not serve the plan on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard/plan"

    assert_response :not_found
  end
end
