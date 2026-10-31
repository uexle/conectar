require "test_helper"

class DashboardsControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    get dashboard_url

    assert_redirected_to login_url
  end

  test "shows the home screen in the new shell when signed in" do
    sign_in_as platform_users(:one)
    get dashboard_url

    assert_response :success
    assert_select "title", text: "Home · conectar"
    assert_select "html[data-ui]"
    assert_select "#chrome", false
    assert_select "main", count: 1
    assert_select "main#main p", text: "A summary of what matters will appear here."
    assert_select "aside#app-shell-sidebar [data-host=portal]", text: "Portal"
    assert_select "aside#app-shell-sidebar [data-host=portal] svg", false
    assert_equal %w[ home organization plan ], css_select("aside#app-shell-sidebar nav a[data-nav-key]").map { |link| link["data-nav-key"] }
    assert_equal [ "Home", "Environment", "Plan" ], css_select("aside#app-shell-sidebar nav a[data-nav-key]").map { |link| link["aria-label"] }
    assert_select "aside#app-shell-sidebar nav p", false
    assert_select "aside nav a[data-nav-key=organization][href=?]", organization_path
    assert_select "aside [role=menu][aria-label=Account] a[href=?]", account_path, text: "Account"
    assert_select "aside [role=menu][aria-label=Account] form[action=?]", logout_path
    assert_select "aside button[aria-haspopup=menu]", text: /Test/
    assert_select "header > div.shrink-0", false
    assert_select "dialog[aria-label='Command palette'] a[role=option][href=?]", account_path, text: "Account"
    assert_select "dialog[aria-label='Command palette'] [data-records-url]", false
    assert_select "a[href*=admin]", false
  end

  test "the portal names its screens in Portuguese" do
    sign_in_as platform_users(:one)
    get dashboard_url, headers: { "Accept-Language" => "pt-BR" }

    assert_equal [ "Início", "Ambiente", "Plano" ], css_select("aside#app-shell-sidebar nav a[data-nav-key]").map { |link| link["aria-label"] }
    assert_select "aside#app-shell-sidebar [data-host=portal]", text: "Portal"
  end

  test "keeps the legacy chrome with the flag" do
    sign_in_as platform_users(:one)
    with_new_interface(false) { get dashboard_url }

    assert_response :success
    assert_select "#chrome"
    assert_select "#app-shell-sidebar", false
    assert_select "h1", false
    assert_select ".card.card-border.bg-base-200", count: 1
    assert_select "h2", false
    assert_select "input[name*=slug]", false
    assert_select "header", false
    assert_select "a", text: "Product", count: 0
  end

  test "staff signed in on the portal still has no admin link" do
    sign_in_as platform_users(:staff)
    get dashboard_url

    assert_response :success
    assert_select "a[href*=admin]", false
  end

  test "the legacy chrome renders a floating sidebar with search, screens and profile" do
    sign_in_as platform_users(:one)
    with_new_interface(false) { get dashboard_url }

    assert_select "[data-controller=sidebar]"
    assert_select "aside button[aria-label=?] #chrome-sidebar-mark", "Open sidebar"
    assert_select "aside a#chrome-sidebar-lockup[href=?]", dashboard_path
    assert_select "aside a #chrome-sidebar-mark", false
    assert_select ".max-w-\\[90rem\\].mx-auto"
    assert_select "aside picture source[srcset=?][media=?]", "/brand/logo-dark.svg", "(prefers-color-scheme: dark)"
    assert_select "aside picture img[src=?]", "/brand/logo-dark-monotone.svg"
    assert_select "input#sidebar-search[class*='placeholder:text-neutral-content']"
    assert_select "kbd", text: "⌘"
    assert_select "kbd", text: "K"
    assert_select "kbd", text: "Ctrl", count: 0
    assert_select "[role=separator]", count: 3
    assert_select "aside [data-section-part], aside [data-section-rail], aside [data-section], #chrome-flyout-models", false
    assert_select "aside li[data-key=organization] a[data-rail-label][aria-label]"
    assert_select ".divider", false
    assert_select "aside a[href=?][aria-current=page]", dashboard_path, text: /Home/
    assert_select "aside a[href=?]", organization_path, text: /Organization/
    assert_select "aside a[href=?]", plan_path, text: /Plans/
    assert_select "aside a[href=?]", account_path, text: /Account/
    assert_select "aside a[href=?] svg", dashboard_path
    assert_select "form[action=?] button[aria-label=?]", logout_path, "Log out"
    assert_select "aside p", text: "One User"
    assert_select "aside p", text: "Test"
    assert_select "button[aria-label=?]", "Collapse sidebar"
    assert_select ".navbar"
    assert_select ".navbar .navbar-center img[alt=?]", "conectar"
    assert_select ".navbar button[aria-label=?]", "Open sidebar"
    assert_select "aside button[aria-label=?]", "Open sidebar"
    assert_select "button[aria-label=?]", "Close sidebar"
    assert_select "aside button", text: /Collapse sidebar/, count: 0
    assert_select ".breadcrumbs", text: /Home/
    assert_select ".breadcrumbs svg", count: 1
    assert_select ".breadcrumbs svg path[d^=?]", "M224,120"
    assert_select ".max-w-\\[90rem\\]"
    assert_select ".max-w-\\[90rem\\] .breadcrumbs", false
    assert_select "main.max-w-4xl"
    assert_select "button.btn-outline", text: "Download", count: 0
    assert_select "a[href*=admin]", false
  end

  test "renders a collapsed shell when the collapsed cookie is set" do
    sign_in_as platform_users(:one)
    cookies[:chrome_collapsed] = "1"
    get dashboard_url
    assert_select "aside#app-shell-sidebar[data-collapsed=true]"

    with_new_interface(false) { get dashboard_url }
    assert_select "#chrome[data-collapsed=true][data-shell=rail]"
    assert_select "#chrome[data-sidebar-collapsed-value=true]"
  end

  test "does not serve the dashboard on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard"

    assert_response :not_found
  end
end
