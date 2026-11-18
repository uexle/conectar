require "test_helper"

class DocsControllerTest < ActionDispatch::IntegrationTest
  test "opens on the first section for a visitor" do
    get docs_url

    assert_response :success
    assert_select "title", "Get a token · API guide · conectar"
    assert_select "h1", count: 1, text: "Get a token"
    assert_select "nav[aria-label='Guide sections'] a[aria-current=page]", count: 1, text: /Get a token/
    assert_select "nav[aria-label='Guide sections'] a[href='/docs/token'] span", text: "POST"
    assert_select "header a.btn[href=?]", signup_path
  end

  test "serves every section with its own title, one h1 and the current item" do
    {
      "token" => "Get a token", "authentication" => "Bearer and Basic", "envelope" => "Envelope",
      "pagination" => "Pagination", "errors" => "Errors", "rate-limit" => "Rate limit"
    }.each do |section, title|
      get docs_url(section: section)

      assert_response :success, section
      assert_select "title", "#{title} · API guide · conectar"
      assert_select "h1", count: 1, text: title
      assert_select "nav a[aria-current=page][href=?]", "/docs/#{section}", text: /#{title}/
      assert_select "select option[selected][value=?]", "/docs/#{section}"
    end
  end

  test "shows the navbar of a signed-in user" do
    sign_in_as platform_users(:one)
    get docs_url(section: "envelope")

    assert_response :success
    assert_select "header a.btn[href=?]", dashboard_path, text: "Dashboard"
  end

  test "points the navbar's Documentation at the guide" do
    get docs_url

    assert_select "header nav a[href='/docs']", text: "Documentation"
    assert_select "header details a[href='/docs']", text: "Documentation"
  end

  test "answers 404 for an unknown section and for the records sections" do
    %w[nope records-list list token.json].each do |section|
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

  test "pt-BR and en share the structure" do
    counts = { "en" => nil, "pt-BR" => nil }.to_h do |locale, _|
      get docs_url(section: "authentication"), headers: { "Accept-Language" => locale }
      [ locale, %w[h1 [role=tablist] [role=tab] [role=region] nav\ li select\ option].map { |selector| css_select(selector).size } ]
    end

    assert_equal counts["en"], counts["pt-BR"]
    assert_select "title", "Bearer e Basic · Guia da API · conectar"
    assert_select "[role=tablist][aria-label=Autenticação]"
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
    assert_select "#response [role=tab]", count: 6
  end
end
