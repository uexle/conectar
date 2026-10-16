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

    assert_select "section#product.landing-hero.bg-base-100[data-controller=?]", "landing-hero"
    assert_select "section#product h1 [data-landing-hero-target=?]", "line", count: 2
    assert_select "section#product h1", text: /Model once\.\s*Publish REST\./
    assert_select "section#product .landing-ascii canvas"
    assert_select "section#product .landing-hero-bridge"
    assert_select "section#product .landing-hero-led"
    assert_select "section#product .landing-hero-bridge", text: /pipeline/
    assert_select "section#product .landing-hero-bridge", text: /live/
    assert_select "section#product .landing-hero-bridge", text: /Published/
    assert_select "section#product .landing-hero-bridge", text: /acme\.conectar\.localhost/, count: 0
    assert_select "section#product .landing-hero-bridge", text: /GET /, count: 0
    assert_select "section#product .landing-hero-mark", count: 0
    assert_select "section#product .landing-hero-strip", count: 0
    assert_select "section#how-it-works h2"
    assert_select "section#how-it-works .landing-stage-kicker", text: /flow/i
    assert_select "#demo #landing-demo"
    assert_select "#landing-demo .landing-demo-chrome"
    assert_select "#landing-demo .landing-demo-address"
    assert_select "#landing-demo .landing-demo-traffic-close"
    assert_select "#landing-demo .landing-demo-history button[data-landing-demo-target=?]", "backButton"
    assert_select "#landing-demo .landing-demo-history button[data-landing-demo-target=?]", "forwardButton"
    assert_select "#landing-demo [role=tablist]", false
    assert_select "#landing-demo button", text: "Model", count: 0
    assert_select "#landing-demo button", text: "API", count: 0
    assert_select "section#pricing h2", text: "Plans"
    assert_select "section#pricing", text: /plans/i
    assert_select "section#pricing", text: /Signup starts on Test/i
    assert_select "section#pricing", text: /not available yet/i
    assert_select "section#pricing h3", text: "Test plan"
    assert_select "section#pricing h3", text: "Standard plan"
    assert_select "section#pricing .badge.badge-outline", text: "Default on signup"
    assert_select "section#pricing", text: /Recommended/, count: 0
    assert_select "section#pricing .landing-plan", count: 2
    assert_select "section#pricing .landing-plan--gated", count: 1
    assert_select "section#pricing .landing-plans", count: 1
    assert_select "section#pricing a[href=?]", "/signup", text: "Create account"
    assert_select "section#pricing", text: /Included at signup/
    assert_select "section#pricing button[disabled]", text: "Request standard plan"
    assert_select "section#pricing", text: /Files up to 5 MB/, count: 0
    assert_select "section#documentation h2"
  end

  test "translates the headline and the navigation" do
    get root_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "h1", text: /Modele uma vez\.\s*Publique REST\./
    assert_select "nav a[href=?]", "/#how-it-works", text: "Como funciona"
    assert_select "nav a[href=?]", "/#pricing", text: "Planos"
    assert_select "nav a[href=?]", "/#documentation", text: "Documentação"
    assert_select "header a.btn[href=?]", "/signup", text: "Criar conta"
    assert_select "header a.btn[href=?]", "/login", text: "Entrar"
    assert_select "a.btn[href=?]", "/#how-it-works", text: "Ver como funciona"
    assert_select "section#pricing", text: /planos/i
    assert_select "section#pricing", text: /Incluído no cadastro/
    assert_select "section#pricing .badge", text: /Padrão ao cadastrar/
    assert_select "section#pricing button[disabled]", text: "Solicitar plano padrão"
  end
end
