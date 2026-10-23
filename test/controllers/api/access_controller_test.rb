require "test_helper"

class Api::AccessControllerTest < ActionDispatch::IntegrationTest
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

  test "shows flags with bearer or basic" do
    get "/api/access", headers: bearer_header(issue_token(platform_users(:one).email)), as: :json
    assert_response :success
    assert_equal true, json_data["jwt_enabled"]
    assert_equal true, json_data["basic_enabled"]

    get "/api/access", headers: basic_header(platform_users(:one).email, "password"), as: :json
    assert_response :success
  end

  test "refuses basic for an account without a password" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Nop", last_name: "Ass", email: "nopass@example.com")
      grant_api!(user, %w[ read ])
    end

    get "/api/access", headers: basic_header("nopass@example.com", "password"), as: :json

    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
  end

  test "returns 401 without credentials and omits www-authenticate" do
    get "/api/access", as: :json

    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
    assert_nil response.headers["WWW-Authenticate"]
  end

  test "returns 401 json when accept is html" do
    get "/api/access", headers: { "Accept" => "text/html" }

    assert_response :unauthorized
    assert_equal "unauthorized", json_error["code"]
  end

  test "announces schemes on 401 only when authorization was sent" do
    get "/api/access", headers: bearer_header("not-a-jwt"), as: :json

    assert_response :unauthorized
    assert_match(/Bearer realm="conectar"/, response.headers["WWW-Authenticate"])
    assert_match(/Basic realm="conectar"/, response.headers["WWW-Authenticate"])
  end

  test "ignores a tenant cookie and uses the bearer" do
    post tenant_login_url(host: tenant_api_host), params: {
      email: platform_users(:one).email, password: "password"
    }

    get "/api/access", as: :json
    assert_response :unauthorized

    get "/api/access", headers: bearer_header(issue_token(platform_users(:one).email)), as: :json
    assert_response :success
  end

  test "rejects bearer and basic together" do
    token = issue_token(platform_users(:one).email)
    basic = Base64.strict_encode64("#{platform_users(:one).email}:password")

    get "/api/access",
        headers: { "Authorization" => "Bearer #{token} Basic #{basic}" },
        as: :json

    assert_response :bad_request
    assert_equal "validation", json_error["code"]
  end

  test "returns 403 when a member presents a valid bearer without api read" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end

    get "/api/access", headers: bearer_header(issue_token("member@example.com")), as: :json

    assert_response :forbidden
    assert_equal "forbidden", json_error["code"]
  end

  test "returns 403 when the user only has api create" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Key", last_name: "Clerk", email: "keys@example.com", password: "password")
      grant_api!(user, %w[ create ])
    end

    get "/api/access", headers: bearer_header(issue_token("keys@example.com")), as: :json
    assert_response :forbidden
  end

  test "authenticates basic when the password contains a colon" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      user.update!(password: "secret:value", password_confirmation: "secret:value")
    end

    get "/api/access", headers: basic_header(platform_users(:one).email, "secret:value"), as: :json
    assert_response :success
  end

  test "password change invalidates basic and leaves jwt valid until expiry" do
    token = issue_token(platform_users(:one).email)
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.find_by!(email: platform_users(:one).email)
      user.update!(password: "newpassword", password_confirmation: "newpassword")
    end

    get "/api/access", headers: basic_header(platform_users(:one).email, "password"), as: :json
    assert_response :unauthorized

    get "/api/access", headers: bearer_header(token), as: :json
    assert_response :success
  end

  test "rejects a jwt issued for another tenant" do
    provision_organization(platform_users(:two), "beta")
    token = issue_token(platform_users(:one).email, slug: "acme")

    host! tenant_api_host("beta")
    get "/api/access", headers: bearer_header(token), as: :json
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

    get "/api/access", headers: bearer_header(token), as: :json
    assert_response :unauthorized
  end

  test "rejects a valid bearer when jwt is off" do
    token = issue_token(platform_users(:one).email)
    Tenancy::Record.with_tenant("acme") { Access::Setting.current.update!(jwt_enabled: false) }

    get "/api/access", headers: bearer_header(token), as: :json

    assert_response :unauthorized
  end

  test "rejects the right password when basic is off" do
    Tenancy::Record.with_tenant("acme") { Access::Setting.current.update!(basic_enabled: false) }

    get "/api/access", headers: basic_header(platform_users(:one).email, "password"), as: :json

    assert_response :unauthorized
  end

  test "rejects a non-object data envelope" do
    patch "/api/access",
          params: { data: [] },
          headers: bearer_header(issue_token(platform_users(:one).email)),
          as: :json

    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]
  end

  test "patches one flag and keeps the other" do
    patch "/api/access",
          params: { data: { jwt_enabled: false } },
          headers: bearer_header(issue_token(platform_users(:one).email)),
          as: :json

    assert_response :success
    assert_equal false, json_data["jwt_enabled"]
    assert_equal true, json_data["basic_enabled"]
  end

  test "refuses to disable both schemes" do
    patch "/api/access",
          params: { data: { jwt_enabled: false, basic_enabled: false } },
          headers: bearer_header(issue_token(platform_users(:one).email)),
          as: :json

    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]
  end

  test "forbids patch without api update" do
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Read", last_name: "Only", email: "readapi@example.com", password: "password")
      grant_api!(user, %w[ read ])
    end

    patch "/api/access",
          params: { data: { jwt_enabled: false } },
          headers: bearer_header(issue_token("readapi@example.com")),
          as: :json

    assert_response :forbidden
  end

  test "rate limits the eleventh basic failure from the same ip" do
    with_rate_limit_cache do
      10.times do
        get "/api/access", headers: basic_header(platform_users(:one).email, "nope"), as: :json
        assert_response :unauthorized
      end

      get "/api/access", headers: basic_header(platform_users(:one).email, "nope"), as: :json

      assert_response :too_many_requests
    end
  end

  test "rate limits a valid jwt after three hundred requests" do
    token = issue_token(platform_users(:one).email)

    with_rate_limit_cache do
      300.times do
        get "/api/access", headers: bearer_header(token), as: :json
        assert_response :success
      end

      get "/api/access", headers: bearer_header(token), as: :json
      assert_response :too_many_requests
    end
  end

  test "returns unavailable when sqlite is locked" do
    token = issue_token(platform_users(:one).email)
    singleton = Access::Setting.singleton_class
    singleton.alias_method :current_without_lock, :current
    singleton.define_method(:current) do
      raise ActiveRecord::StatementInvalid, "SQLite3::BusyException: database is locked"
    end

    get "/api/access", headers: bearer_header(token), as: :json

    assert_response :service_unavailable
    assert_equal "unavailable", json_error["code"]
    assert_equal "3", response.headers["Retry-After"]
  ensure
    singleton = Access::Setting.singleton_class
    if singleton.method_defined?(:current_without_lock)
      singleton.alias_method :current, :current_without_lock
      singleton.remove_method :current_without_lock
    end
  end
end
