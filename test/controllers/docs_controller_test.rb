require "test_helper"

class DocsControllerTest < ActionDispatch::IntegrationTest
  test "opens on the first section for a visitor" do
    get docs_url

    assert_response :success
    assert_select "title", "Get a token · API guide · conectar"
    assert_select "h1", count: 1, text: "Get a token"
    assert_select "nav[aria-label='Guide sections'] a[aria-current=page]", count: 1, text: /Get a token/
    assert_select "nav[aria-label='Guide sections'] a[href='/docs/token'] span", text: "POST"
  end

  test "serves every section with its own title, one h1 and the current item" do
    {
      "token" => "Get a token", "authentication" => "Bearer and Basic", "envelope" => "Envelope",
      "pagination" => "Pagination", "errors" => "Errors", "rate-limit" => "Rate limit",
      "records-list" => "List orders", "records-show" => "Get a record of orders", "records-create" => "Create a record in orders",
      "records-update" => "Update a record of orders", "records-delete" => "Delete a record of orders"
    }.each do |section, title|
      get docs_url(section: section)

      assert_response :success, section
      assert_select "title", "#{title} · API guide · conectar"
      assert_select "h1", count: 1, text: title
      assert_select "nav a[aria-current=page][href=?]", "/docs/#{section}", count: 1
      assert_select "select option[selected][value=?]", "/docs/#{section}"
    end
  end

  test "renders in the public frame: navigation with Docs current, the 1248 px container and the graphite footer" do
    %w[/docs /docs/records-list].each do |path|
      get path

      assert_select "body > div > a[href='#main']", text: "Skip to content"
      assert_select "header nav[aria-label=Main] a", count: 8
      assert_select "header > div nav a[aria-current=page][href='/docs']", count: 1, text: "Docs"
      assert_select "header > div nav a[href='/#product']", text: "Product"
      assert_select "header > div nav a[href='/#documentation']", text: "API"
      assert_select "header > div nav a[href='/#pricing']", text: "Pricing"
      assert_select "header > div a[href='/login']", text: "Log in"
      assert_select "header > div a[href='/signup']", text: "Create account"
      assert_select "header a[href='/dashboard']", count: 0
      assert_select "main#main.max-w-\\[78rem\\] nav[aria-label='Guide sections']"
      assert_select "footer.bg-ui-graphite img[src='/brand/full-logo-dark-monotone.svg']"
      assert_select "footer form[action='/preferences']", count: 2
      assert_select ".btn, .landing-shell, .landing-surface, [data-controller~=landing-nav]", count: 0
      assert_no_match "Download", response.body
    end
  end

  test "signed in, the navigation and the footer lead to the dashboard instead of Log in and Create account" do
    sign_in_as platform_users(:one)
    get docs_url(section: "envelope")

    assert_response :success
    assert_select "header > div a[href='/dashboard']", text: "Dashboard"
    assert_select "header dialog a[href='/dashboard']", text: "Dashboard"
    assert_select "footer a[href='/dashboard']", text: "Dashboard"
    assert_select "a[href='/login'], a[href='/signup']", count: 0
  end

  test "has no global shortcuts: no command palette and no keyboard controller" do
    get docs_url

    assert_select "[data-controller~=keyboard], [data-controller~=command-palette], [aria-keyshortcuts]", count: 0
  end

  test "answers 404 for an unknown section" do
    %w[nope records list records-nope records-list.json token.json].each do |section|
      get "/docs/#{section}"

      assert_response :not_found, section
    end
  end

  test "answers 404 on admin and on a tenant host" do
    get "http://admin.conectar.localhost/docs"
    assert_response :not_found

    get "http://acme.conectar.localhost/docs"
    assert_response :not_found
  end

  test "the rate limit lede counts the token and failed credentials per IP and authenticated calls per person" do
    { "pt-BR" => [ "credencial tem um teto", "por IP", "por pessoa" ], "en" => [ "credential has a call limit", "per IP", "per person" ] }.each do |locale, (old, ip, person)|
      get docs_url(section: "rate-limit"), headers: { "Accept-Language" => locale }

      lede = css_select("h1 ~ p").first.text
      assert_no_match old, lede, locale
      assert_includes lede, ip, locale
      assert_includes lede, person, locale
      assert_includes lede, "429", locale
      assert_includes lede, "Retry-After", locale
    end
  end

  test "pt-BR and en share the structure" do
    counts = { "en" => nil, "pt-BR" => nil }.to_h do |locale, _|
      %w[authentication records-create].flat_map do |section|
        get docs_url(section: section), headers: { "Accept-Language" => locale }
        %w[h1 [role=tablist] [role=tab] [role=region] nav\ li select\ option aside\ button [data-field-key]].map { |selector| css_select(selector).size }
      end.then { |sizes| [ locale, sizes ] }
    end

    assert_equal counts["en"], counts["pt-BR"]
    assert_select "title", "Criar registro em pedidos · Guia da API · conectar"
    assert_select "[role=tablist][aria-label=Autenticação]"
    assert_select "aside[aria-label=Campos] p", text: "As chaves são os identificadores dos campos da tabela."
  end

  test "examples use the fictional project on the request's apex and nothing internal" do
    get docs_url(section: "authentication")

    assert_includes response.body, "https://exemplo.conectar.localhost/api/projects/loja/pedidos"
    assert_not_includes response.body, "sqlite3"
    assert_not_includes response.body, "3 min"
    assert_select "#request [role=tablist][aria-label=Authentication] [role=tab]", count: 2
    assert_select "#request [role=tablist][aria-label=Language] [role=tab]", count: 3
    assert_select "#request [data-ui--code-panel-target=variant]", count: 6
    assert_select "#request [data-ui--code-panel-target=variant]:not([hidden])", count: 1, text: /Bearer \$TOKEN/
  end

  test "getting a token has no authentication selector and the guide topics have no request" do
    get docs_url(section: "token")
    assert_select "#request [role=tablist]", count: 1
    assert_select "#request [data-ui--code-panel-target=variant]", count: 3

    get docs_url(section: "errors")
    assert_select "#request", false
    assert_select "#response [role=tab]", count: 8
  end

  test "a signed-in user sees the records sections too" do
    sign_in_as platform_users(:one)

    %w[records-list records-show records-create records-update records-delete].each do |section|
      get docs_url(section: section)
      assert_response :success, section
    end
  end

  test "the navigation lists Records after Getting started with the method badges and the records kicker" do
    get docs_url(section: "records-update")

    groups = css_select("nav[aria-label='Guide sections'] > div > span").map(&:text)
    assert_equal [ "Getting started", "Records" ], groups
    items = css_select("nav[aria-label='Guide sections'] div:nth-of-type(2) a").map { |link| [ link.at_css("span").text, link.children.last.text ] }
    assert_equal [ %w[GET List], [ "GET", "Get one" ], %w[POST Create], %w[PATCH Update], %w[DELETE Delete] ], items
    assert_select "nav a[aria-current=page][href='/docs/records-update']", text: /Update/
    assert_select "header p", text: /Records · Update/
    assert_select "select option[selected]", text: "Records · Update"
  end

  test "the fields column comes on list, show, create and update, not on delete or Getting started" do
    { "records-list" => 11, "records-show" => 9, "records-create" => 6, "records-update" => 6 }.each do |section, count|
      get docs_url(section: section)

      assert_select "aside[aria-label] h2 button[aria-expanded=true][aria-controls=fields-list]", count: 1
      assert_select "aside #fields-list button[aria-pressed=false]", count: count
      assert_select "aside h2 button span", text: count.to_s
      assert_select "#response [data-field-key=codigo]"
    end
    assert_select "aside p", text: "All optional in this call."

    %w[records-delete token errors].each do |section|
      get docs_url(section: section)

      assert_select "aside", false, section
      assert_select "[data-field-key]", false, section
    end
  end

  test "deleting shows the 204 note without JSON and a disabled Copy" do
    get docs_url(section: "records-delete")

    assert_select "#response [data-ui--code-panel-target=variant]:not([hidden])" do
      assert_select "pre", false
      assert_select "p", text: /No body/
    end
    assert_select "#response button[data-action='clipboard#copy'][disabled]"
    assert_select "#request button[data-action='clipboard#copy']:not([disabled])"
    assert_select "#response select[aria-label='Response code'][aria-controls=response-code] option", count: 4
  end

  test "records titles in pt-BR" do
    get docs_url(section: "records-show"), headers: { "Accept-Language" => "pt-BR" }

    assert_select "title", "Ler um registro de pedidos · Guia da API · conectar"
    assert_select "header p", text: /Registros · Ler um/
    assert_select "aside[aria-label='Campos do registro']"
  end
end
