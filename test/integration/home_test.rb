require "test_helper"

class HomeTest < ActionDispatch::IntegrationTest
  test "shows navigation, demo and access buttons" do
    get root_url

    assert_response :success
    assert_select "header img[src=?][alt=?]", "/brand/full-logo-light.svg", "conectar"
    assert_select "footer a[href=?]", "/#product", text: /Back to top/
    assert_select "footer img", false
    assert_select "section#documentation.bg-base-100"
    assert_select "nav a[href=?]", "/#how-it-works", text: "How it works"
    assert_select "nav a[href=?]", "/#pricing", text: "Plans"
    assert_select "nav a[href=?]", "/#documentation", text: "Documentation"
    assert_select "nav button[disabled]", text: "Download"
    assert_select "a.btn[href=?]", "/signup", text: "Create account"
    assert_select "a.btn[href=?]", "/login", text: "Log in"
    assert_select "a.btn[href=?]", "/#how-it-works", text: "See how it works"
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
    assert_select "#landing-panel-api.landing-demo-api"
    assert_select "#landing-panel-api .landing-demo-api-method", text: "GET"
    assert_select "#landing-panel-api .landing-demo-api-send", text: "Send"
    assert_select "#landing-panel-api .landing-demo-api-status", text: "200 OK"
    assert_select "#landing-panel-api .landing-demo-api-response-label", text: "Response"
    assert_select "#landing-panel-api .landing-demo-api-auth", text: /Basic/
    assert_select "#landing-panel-api .landing-demo-api-auth", text: /owner@acme\.test/
    assert_select "#landing-panel-api .landing-demo-api-body", text: /Acme Logistics/
    assert_select "#landing-panel-api button.landing-demo-api-copy", text: /Copy curl/
    assert_select "#landing-demo [data-live-host=?]", "acme.conectar.localhost · API"
    assert_select "section#pricing.landing-pricing-band.bg-base-100"
    assert_select "section#pricing .landing-pricing-ascii[data-controller=?]", "landing-ascii"
    assert_select "section#pricing .landing-pricing-ascii[data-landing-ascii-mode-value=?]", "dots"
    assert_select "section#pricing .landing-pricing-ascii[data-landing-ascii-interactive-value=?]", "true"
    assert_select "section#pricing .landing-pricing-ascii canvas"
    assert_select "section#documentation.border-t", false
    assert_select "section#pricing h2", text: "Start free"
    assert_select "section#pricing", text: /plans/i
    assert_select "section#pricing", text: /Both plans are free/
    assert_select "section#pricing h3", text: "Test plan"
    assert_select "section#pricing h3", text: "Standard plan"
    assert_select "section#pricing .landing-plan-badge", text: "Default on signup"
    assert_select "section#pricing", text: /Recommended/, count: 0
    assert_select "section#pricing .landing-plan", count: 2
    assert_select "section#pricing .landing-plan--featured", count: 1
    assert_select "section#pricing .landing-plan--gated", count: 1
    assert_select "section#pricing .landing-plan-footer--featured", count: 1
    assert_select "section#pricing .landing-plans", count: 1
    assert_select "section#pricing .landing-plan-price", text: /Free/i
    assert_select "section#pricing a[href=?]", "/signup", text: "Create account"
    assert_select "section#pricing", text: /Included at signup/, count: 0
    assert_select "section#pricing button[disabled]", text: "Available soon"
    assert_select "section#pricing", text: /Files up to 5 MB/, count: 0
    assert_select "section#pricing [data-controller=?]", "reveal", count: 0
    assert_select "section#documentation h2", text: "Documentation"
    assert_select "section#documentation", text: /docs/i
    assert_select "section#documentation", text: /API reference is on the way/
    assert_select "section#documentation [data-controller=?]", "reveal", count: 0
    assert_select "section#documentation a[href=?]", "/#demo", count: 0
    assert_select "section#documentation button.btn-outline[disabled]", text: /Available soon/
    assert_select "section#documentation .landing-docs-panel[aria-hidden=?]", "true", count: 1
    assert_select "section#documentation [data-controller=?]", "landing-docs-panel", count: 1
    assert_select "section#documentation .landing-docs-term-shell", count: 1
    assert_select "section#documentation .landing-docs-scenes [data-scene-id=?]", "get", count: 1
    assert_select "section#documentation .landing-docs-scenes [data-scene-id=?]", "post", count: 1
    assert_select "section#documentation .landing-docs-scenes", text: /curl -s https:\/\/acme\.conectar\.localhost\/api\/projects\/demo\/customers\/1/
    assert_select "section#documentation .landing-docs-scenes", text: /POST/
    assert_select "section#documentation .landing-docs-scenes", text: /201 Created/
  end

  test "translates the headline and the navigation" do
    get root_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "h1", text: /Modele uma vez\.\s*Publique REST\./
    assert_select "nav a[href=?]", "/#how-it-works", text: "Como funciona"
    assert_select "nav a[href=?]", "/#pricing", text: "Planos"
    assert_select "nav a[href=?]", "/#documentation", text: "Documentação"
    assert_select "nav button[disabled]", text: "Download"
    assert_select "header a.btn[href=?]", "/signup", text: "Criar conta"
    assert_select "header a.btn[href=?]", "/login", text: "Entrar"
    assert_select "a.btn[href=?]", "/#how-it-works", text: "Ver como funciona"
    assert_select "section#pricing h2", text: "Comece grátis"
    assert_select "section#pricing", text: /planos/i
    assert_select "section#pricing", text: /Os dois planos são gratuitos/
    assert_select "section#pricing", text: /Incluído no cadastro/, count: 0
    assert_select "section#pricing .badge", text: /Padrão ao cadastrar/
    assert_select "section#pricing button[disabled]", text: "Disponível em breve"
    assert_select "section#documentation h2", text: "Documentação"
    assert_select "section#documentation button[disabled]", text: "Disponível em breve"
    assert_select "section#documentation .landing-docs-term-shell", count: 1
    assert_select "section#documentation .landing-docs-scenes", text: %r{/api/projects/demo/customers}
  end
end
