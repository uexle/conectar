require "test_helper"

class TenantApiCorsTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_api_host
  end

  teardown do
    destroy_tenant "acme"
  end

  test "allows API preflights from different browser origins" do
    [ "https://client.example", "http://localhost:8080" ].each do |origin|
      options "/api/account", headers: preflight_headers(origin)

      assert_response :success
      assert_equal "*", response.headers["Access-Control-Allow-Origin"]
      assert_includes response.headers["Access-Control-Allow-Headers"].downcase, "authorization"
      assert_includes response.headers["Access-Control-Allow-Headers"].downcase, "content-type"
      assert_includes response.headers["Access-Control-Allow-Methods"].split(", "), "PATCH"
      assert_nil response.headers["Access-Control-Allow-Credentials"]
    end
  end

  test "returns readable token, authenticated and unauthorized responses" do
    headers = { "Origin" => "https://client.example" }

    post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }, headers:, as: :json
    assert_response :success
    assert_equal "*", response.headers["Access-Control-Allow-Origin"]
    token = json_data.fetch("token")

    get "/api/account", headers: headers.merge(bearer_header(token))
    assert_response :success
    assert_equal "*", response.headers["Access-Control-Allow-Origin"]
    assert_nil response.headers["Access-Control-Allow-Credentials"]

    get "/api/account", headers: headers
    assert_response :unauthorized
    assert_equal "*", response.headers["Access-Control-Allow-Origin"]
    assert_equal "unauthorized", json_error["code"]
    assert_includes response.headers["Access-Control-Expose-Headers"].downcase, "retry-after"
  end

  test "keeps HTML paths and other hosts outside CORS" do
    origin = "https://client.example"

    get "/login", headers: { "Origin" => origin }
    assert_response :success
    assert_nil response.headers["Access-Control-Allow-Origin"]

    options "/login", headers: preflight_headers(origin)
    assert_response :not_found
    assert_nil response.headers["Access-Control-Allow-Origin"]

    %w[ conectar.localhost admin.conectar.localhost missing.conectar.localhost ].each do |host|
      host! host
      options "/api/account", headers: preflight_headers(origin)

      assert_response :not_found
      assert_nil response.headers["Access-Control-Allow-Origin"]
    end
  end

  private
  def preflight_headers(origin)
    {
      "Origin" => origin,
      "Access-Control-Request-Method" => "PATCH",
      "Access-Control-Request-Headers" => "authorization, content-type"
    }
  end
end
