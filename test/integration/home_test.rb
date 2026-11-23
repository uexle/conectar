require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "shares public navigation and preferences with the API guide" do
    [ root_url, docs_url ].each do |url|
      get url

      assert_response :success
      assert_select "main#main[tabindex='-1']", count: 1
      assert_select "header img[src=?][alt=?]", "/brand/full-logo-light.svg", "conectar"
      assert_select "header nav a[href='/#product']", text: "Product"
      assert_select "header nav a[href='/#documentation']", text: "API"
      assert_select "header nav a[href='/#pricing']", text: "Pricing"
      assert_select "header nav a[href='/docs']", text: "Docs"
      assert_select "header a[href='/signup']", text: "Create account"
      assert_select "header a[href='/login']", text: "Log in"
      assert_select "header button[aria-controls='public-menu']"
      assert_select "footer a[href='/#how-it-works']"
      assert_select "footer form[action='/preferences']", count: 2
    end
  end

  test "shows dashboard actions to someone with a portal session" do
    sign_in_as platform_users(:one)
    get root_url

    assert_select "header a[href=?]", dashboard_path, text: "Dashboard"
    assert_select "#product a[href=?]", dashboard_path, text: "Dashboard"
    assert_select "#product a[href=?]", docs_path, text: /View the API guide/
    assert_select "#pricing a[href=?]", plan_path, text: "Plans"
    assert_select "header a[href=?]", signup_path, false
    assert_select "header a[href=?]", login_path, false
  end

  test "renders the full composition and the interactive examples with initial content" do
    get root_url

    assert_select "#product h1", count: 1 do
      assert_select "[data-landing-hero-target=copy]:not([hidden])", text: "Keep your data in order."
      assert_select "[data-landing-hero-target=copy][hidden]", text: "From table to API, in one place."
    end
    assert_select "#product [aria-hidden=true] canvas[hidden]"
    assert_select "#how-it-works #demo [role=tab]", count: 5
    assert_select ".landing-journey-flow > li", count: 5
    assert_select "button[disabled][popovertarget=landing-order-status-panel][aria-label='Order #1041 status']", text: "Open"
    assert_select "#landing-order-status-panel [role=menuitem]", count: 5
    assert_select "pre.landing-record-response", text: /"id": 1041.*"status": "em_aberto"/m
    assert_select "#landing-request [role=tab]", count: 3
    assert_select "#landing-response [role=tab]", count: 4
    assert_select "#documentation a[href='/docs']"
    assert_select "#pricing a[href='/signup']"
    assert_select "#pricing button[disabled]", text: "Not yet available"
  end

  test "translates the headlines and the shared navigation" do
    get root_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "html[lang=pt-BR]"
    assert_select "h1 [data-landing-hero-target=copy]:not([hidden])", text: "Os seus dados, em ordem."
    assert_select "h1 [data-landing-hero-target=copy][hidden]", text: "Da tabela à API, no mesmo lugar."
    assert_select "header nav a[href='/#product']", text: "Produto"
    assert_select "#product a[href='/docs']", text: /Ver o guia da API/
  end
end
