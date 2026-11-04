require "test_helper"

class Api::TokensControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_api_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "mints a bearer token for an owner" do
    post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }, as: :json

    assert_response :success
    assert_equal "Bearer", json_data["token_type"]
    assert_equal 3600, json_data["expires_in"]
    Tenancy::Record.with_tenant("acme") do
      assert_equal Organizations::User.find_by!(email: platform_users(:one).email),
                   Access::Token.verify(json_data["token"])
    end
  end

  test "returns the same 401 when the password is wrong or the user has no api read" do
    post "/api/tokens", params: { email: platform_users(:one).email, password: "nope" }, as: :json
    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
    assert_nil response.headers["WWW-Authenticate"]

    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post "/api/tokens", params: { email: "member@example.com", password: "password" }, as: :json
    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
  end

  test "returns the same 401 for an account without a password" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Nop", last_name: "Ass", email: "nopass@example.com")
      grant_api!(user, %w[ read ])
    end

    post "/api/tokens", params: { email: "nopass@example.com", password: "password" }, as: :json

    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
    assert_nil response.headers["WWW-Authenticate"]
    assert_nil response.parsed_body["token"]
  end

  test "returns 401 for staff credentials that exist only on the control plane" do
    post "/api/tokens", params: { email: platform_users(:staff).email, password: "password" }, as: :json

    assert_response :unauthorized
  end

  test "returns 401 when jwt is off even with the right password" do
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:access].update(jwt_enabled: false) }

    post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }, as: :json

    assert_response :unauthorized
  end

  test "returns 401 when the user edits settings but cannot read the api" do
    email = "keys@example.com"
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Key", last_name: "Clerk", email:, password: "password")
      grant_tenant!(user, "settings", %w[ read update ])
    end

    post "/api/tokens", params: { email:, password: "password" }, as: :json
    assert_response :unauthorized
  end

  test "rejects a write that is not json" do
    post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }

    assert_response :unsupported_media_type
    assert_equal "unsupported_media_type", json_error["code"]
  end

  test "rejects a payload larger than eight megabytes" do
    post "/api/tokens",
         params: { email: platform_users(:one).email, password: "password" }.to_json,
         headers: { "Content-Type" => "application/json", "Content-Length" => (8.megabytes + 1).to_s }

    assert_response :content_too_large
    assert_equal "payload_too_large", json_error["code"]
  end

  test "rate limits the eleventh token post from the same ip" do
    with_rate_limit_cache do
      10.times do |i|
        post "/api/tokens", params: { email: "missing-#{i}@example.com", password: "password" }, as: :json
        assert_response :unauthorized
      end

      post "/api/tokens", params: { email: "missing-10@example.com", password: "password" }, as: :json

      assert_response :too_many_requests
      assert_equal "rate_limited", json_error["code"]
      assert_equal "180", response.headers["Retry-After"]
    end
  end

  test "an anonymous get does not consume the token bucket" do
    with_rate_limit_cache do
      get "/api/account", as: :json
      assert_response :unauthorized

      post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }, as: :json
      assert_response :success
    end
  end

  test "does not route tokens on the apex or admin hosts" do
    host! "conectar.localhost"
    post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }, as: :json
    assert_response :not_found

    host! "admin.conectar.localhost"
    post "/api/tokens", params: { email: platform_users(:one).email, password: "password" }, as: :json
    assert_response :not_found
  end
end
