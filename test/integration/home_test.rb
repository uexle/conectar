require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "shows the lockup, the navigation and the access buttons" do
    get root_url

    assert_response :success
    assert_select "img[src=?][alt=?][width=?][height=?]", "/brand/full-logo-light.svg", "conectar", "112", "32"
    assert_select "nav a[href=?]", "/#product", text: "Product"
    assert_select "nav a[href=?]", "/#pricing", text: "Pricing"
    assert_select "nav a[href=?]", "/#documentation", text: "Documentation"
    assert_select "nav .btn", false
    assert_select "details summary[aria-label=?]", "Menu"
    assert_select "details a[href=?]", "/#product"
    assert_select "details button", text: "Download"
    assert_select "details li.sm\\:hidden a[href=?]", "/login", text: "Log in"
    assert_select "button.btn-outline", text: "Download"
    assert_select "a.btn[href=?]", "/login", text: "Log in"
    assert_select ".btn-primary", false
  end

  test "shows dashboard instead of log in when signed in" do
    sign_in_as platform_users(:one)
    get root_url

    assert_select "a.btn[href=?]", dashboard_path, text: "Dashboard"
    assert_select "a.btn[href=?]", login_path, false
    assert_select "details li.sm\\:hidden a[href=?]", dashboard_path, text: "Dashboard"
  end

  test "anchors the sections the navigation points to" do
    get root_url

    assert_select "section#product h1"
    assert_select "section#documentation h2"
  end

  test "translates the headline and the navigation" do
    get root_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "h1", text: "Modele seus dados, publique a API"
    assert_select "nav a[href=?]", "/#product", text: "Produto"
    assert_select "nav a[href=?]", "/#pricing", text: "Preços"
    assert_select "nav a[href=?]", "/#documentation", text: "Documentação"
    assert_select "button.btn-outline", text: "Download"
    assert_select "a.btn[href=?]", "/login", text: "Entrar"
    assert_select "details li.sm\\:hidden a[href=?]", "/login", text: "Entrar"
  end
end
