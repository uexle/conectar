require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "shows navigation, demo and access buttons" do
    get root_url

    assert_response :success
    assert_select "img[src=?][alt=?]", "/brand/full-logo-light.svg", "conectar"
    assert_select "nav a[href=?]", "/#how-it-works", text: "How it works"
    assert_select "nav a[href=?]", "/#pricing", text: "Plans"
    assert_select "nav a[href=?]", "/#documentation", text: "Documentation"
    assert_select "a.btn[href=?]", "/signup", text: "Create account"
    assert_select "a.btn[href=?]", "/login", text: "Log in"
    assert_select "a.btn[href=?]", "/#how-it-works", text: "See how it works"
    assert_select "button", text: "Download", count: 0
    assert_select "button", text: "Publish"
    assert_select "#landing-demo"
    assert_select "section#how-it-works"
    assert_select "section#pricing"
    assert_select "section#documentation"
    assert_select ".btn-primary", false
  end

  test "shows dashboard instead of signup when signed in" do
    sign_in_as platform_users(:one)
    get root_url

    assert_select "header a.btn[href=?]", dashboard_path, text: "Dashboard"
    assert_select "header a.btn[href=?]", signup_path, false
    assert_select "header a.btn[href=?]", login_path, false
  end

  test "anchors the sections the navigation points to" do
    get root_url

    assert_select "section#product h1"
    assert_select "section#how-it-works h2"
    assert_select "#demo #landing-demo"
    assert_select "section#pricing h2"
    assert_select "section#pricing h3", text: "Test plan"
    assert_select "section#pricing h3", text: "Standard plan"
    assert_select "section#pricing a[href=?]", "/signup", text: "Create account"
    assert_select "section#pricing button[disabled]", text: "Request standard plan"
    assert_select "section#documentation h2"
  end

  test "translates the headline and the navigation" do
    get root_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "h1", text: "Modele seus dados, publique a API"
    assert_select "nav a[href=?]", "/#how-it-works", text: "Como funciona"
    assert_select "nav a[href=?]", "/#pricing", text: "Planos"
    assert_select "nav a[href=?]", "/#documentation", text: "Documentação"
    assert_select "header a.btn[href=?]", "/signup", text: "Criar conta"
    assert_select "header a.btn[href=?]", "/login", text: "Entrar"
    assert_select "a.btn[href=?]", "/#how-it-works", text: "Ver como funciona"
    assert_select "section#pricing button[disabled]", text: "Solicitar plano padrão"
  end
end
