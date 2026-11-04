require "test_helper"

# Api::Authentication through one authenticated endpoint (`GET /api/account`): every /api route
# shares the same before_actions.
class Api::AuthenticationTest < ActionDispatch::IntegrationTest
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

  test "accepts bearer and basic in a tenant without settings rows" do
    Tenancy::Record.with_tenant("acme") { assert_empty Organizations::Setting.all }

    get "/api/account", headers: bearer_header(issue_token(platform_users(:one).email)), as: :json
    assert_response :success

    get "/api/account", headers: basic_header(platform_users(:one).email, "password"), as: :json
    assert_response :success
  end

  test "no longer routes the access flags" do
    headers = bearer_header(issue_token(platform_users(:one).email))

    get "/api/access", headers:, as: :json
    assert_response :not_found

    patch "/api/access", params: { data: { jwt_enabled: false } }, headers:, as: :json
    assert_response :not_found
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:access].jwt_enabled }
  end

  test "refuses basic for an account without a password" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Nop", last_name: "Ass", email: "nopass@example.com")
      grant_api!(user, %w[ read ])
    end

    get "/api/account", headers: basic_header("nopass@example.com", "password"), as: :json

    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
  end

  test "returns 401 without credentials and omits www-authenticate" do
    get "/api/account", as: :json

    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
    assert_nil response.headers["WWW-Authenticate"]
  end

  test "returns 401 json when accept is html" do
    get "/api/account", headers: { "Accept" => "text/html" }

    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
  end

  test "announces schemes on 401 only when authorization was sent" do
    get "/api/account", headers: bearer_header("not-a-jwt"), as: :json

    assert_response :unauthorized
    assert_match(/Bearer realm="conectar"/, response.headers["WWW-Authenticate"])
    assert_match(/Basic realm="conectar"/, response.headers["WWW-Authenticate"])
  end

  test "ignores a tenant cookie and uses the bearer" do
    post tenant_login_url(host: tenant_api_host), params: {
      email: platform_users(:one).email, password: "password"
    }

    get "/api/account", as: :json
    assert_response :unauthorized

    get "/api/account", headers: bearer_header(issue_token(platform_users(:one).email)), as: :json
    assert_response :success
  end

  test "rejects bearer and basic together" do
    token = issue_token(platform_users(:one).email)
    basic = Base64.strict_encode64("#{platform_users(:one).email}:password")

    get "/api/account",
        headers: { "Authorization" => "Bearer #{token} Basic #{basic}" },
        as: :json

    assert_response :bad_request
    assert_equal "validation", json_error["code"]
  end

  test "returns 403 when a member presents a valid bearer without api read" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end

    get "/api/account", headers: bearer_header(issue_token("member@example.com")), as: :json

    assert_response :forbidden
    assert_equal "forbidden", json_error["code"]
  end

  test "returns 403 when the user edits settings but cannot read the api" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Key", last_name: "Clerk", email: "keys@example.com", password: "password")
      grant_tenant!(user, "settings", %w[ read update ])
    end

    get "/api/account", headers: bearer_header(issue_token("keys@example.com")), as: :json
    assert_response :forbidden
  end

  test "authenticates basic when the password contains a colon" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      user.update!(password: "secret:value", password_confirmation: "secret:value")
    end

    get "/api/account", headers: basic_header(platform_users(:one).email, "secret:value"), as: :json
    assert_response :success
  end

  test "password change invalidates basic and leaves jwt valid until expiry" do
    token = issue_token(platform_users(:one).email)
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      user.update!(password: "newpassword", password_confirmation: "newpassword")
    end

    get "/api/account", headers: basic_header(platform_users(:one).email, "password"), as: :json
    assert_response :unauthorized

    get "/api/account", headers: bearer_header(token), as: :json
    assert_response :success
  end

  test "rejects a jwt issued for another tenant" do
    provision_organization(platform_users(:two), "beta")
    token = issue_token(platform_users(:one).email, slug: "acme")

    host! tenant_api_host("beta")
    get "/api/account", headers: bearer_header(token), as: :json
    assert_response :unauthorized
  ensure
    destroy_tenant "beta"
  end

  test "rejects a jwt whose subject no longer exists" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Temp", last_name: "User", email: "temp@example.com", password: "password")
      grant_api!(user, %w[ read ])
    end
    token = issue_token("temp@example.com")
    Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: "temp@example.com").destroy! }

    get "/api/account", headers: bearer_header(token), as: :json
    assert_response :unauthorized
  end

  test "rejects a valid bearer when jwt is off" do
    token = issue_token(platform_users(:one).email)
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:access].update(jwt_enabled: false) }

    get "/api/account", headers: bearer_header(token), as: :json

    assert_response :unauthorized
  end

  test "rejects the right password when basic is off" do
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:access].update(basic_enabled: false) }

    get "/api/account", headers: basic_header(platform_users(:one).email, "password"), as: :json

    assert_response :unauthorized
  end

  test "rate limits the eleventh basic failure from the same ip" do
    with_rate_limit_cache do
      10.times do
        get "/api/account", headers: basic_header(platform_users(:one).email, "nope"), as: :json
        assert_response :unauthorized
      end

      get "/api/account", headers: basic_header(platform_users(:one).email, "nope"), as: :json

      assert_response :too_many_requests
    end
  end

  test "rate limits the thirty first invalid jwt from the same ip" do
    with_rate_limit_cache do
      30.times do
        get "/api/account", headers: bearer_header("nope"), as: :json
        assert_response :unauthorized
      end

      get "/api/account", headers: bearer_header(issue_token(platform_users(:one).email)), as: :json

      assert_response :too_many_requests
      assert_equal "rate_limited", json_error["code"]
      assert_equal "180", response.headers["Retry-After"]
    end
  end

  test "rate limits a valid jwt after three hundred requests" do
    token = issue_token(platform_users(:one).email)

    with_rate_limit_cache do
      300.times do
        get "/api/account", headers: bearer_header(token), as: :json
        assert_response :success
      end

      get "/api/account", headers: bearer_header(token), as: :json
      assert_response :too_many_requests
    end
  end

  test "returns unavailable when sqlite is locked" do
    token = issue_token(platform_users(:one).email)
    singleton = Organizations::Setting.singleton_class
    singleton.alias_method :section_without_lock, :[]
    singleton.define_method(:[]) do |_name|
      raise ActiveRecord::StatementInvalid, "SQLite3::BusyException: database is locked"
    end

    get "/api/account", headers: bearer_header(token), as: :json

    assert_response :service_unavailable
    assert_equal "unavailable", json_error["code"]
    assert_equal "3", response.headers["Retry-After"]
  ensure
    singleton = Organizations::Setting.singleton_class
    if singleton.method_defined?(:section_without_lock)
      singleton.alias_method :[], :section_without_lock
      singleton.remove_method :section_without_lock
    end
  end
end
