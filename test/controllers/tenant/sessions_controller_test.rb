require "test_helper"

class Tenant::SessionsControllerTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper, GoogleTestHelper
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! "acme.conectar.localhost"
  end

  teardown do
    sign_out
    destroy_tenant "acme", "pendingorg", "other"
    Platform::Organization.delete_all
  end

  test "new" do
    get tenant_login_url

    assert_response :success
    assert_select "nav", false
    assert_select "a[href=?] img[alt=?]", tenant_login_path, "conectar"
    assert_select "title", text: "Log in to Acme · conectar"
    assert_select "section header" do
      assert_select "[aria-hidden=true]", text: "A"
      assert_select "h1", count: 1, text: "Log in to Acme"
      assert_select "p.font-ui-mono", "acme.conectar.localhost"
    end
    assert_select "label", text: "Email"
    assert_select "a[href*=signup]", false
    assert_select "a[href=?]", new_tenant_password_path, text: "Forgot password"
    assert_select "a[href=?]", new_tenant_session_email_code_path, text: "Get a code by email"
    assert_select "form[action*=google]", false
    assert_select "div", text: "Your account here belongs to this environment. The portal one is another."
    assert_select "form[action=?]", tenant_login_path
  end

  test "create with an account that has no password fails like a wrong password" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    end

    post tenant_login_url, params: { email: platform_users(:one).email, password: "wrong" }
    wrong_password = flash.to_hash

    post tenant_login_url, params: { email: "nopass@example.com", password: "wrong" }

    assert_redirected_to tenant_login_url
    assert_equal wrong_password, flash.to_hash
    assert_nil cookies[:session_token]
  end

  test "create with cloned credentials" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }

    assert_redirected_to tenant_root_url(host: "acme.conectar.localhost")
    assert cookies[:session_token]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "create with a portal user from another organization is rejected" do
    post tenant_login_url, params: { email: platform_users(:two).email, password: "password" }

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
    assert_nil cookies[:session_token]
  end

  test "create with invalid credentials" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "wrong" }

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
    assert_nil cookies[:session_token]

    follow_redirect!
    assert_select "[role=alert]", "Incorrect email or password."
  end

  test "destroy" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }

    user = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email) }
    channel = "action_cable/#{[ "acme", user.to_gid_param ].sort.join(":")}"

    assert_broadcast_on(channel, type: "disconnect", reconnect: true) { delete tenant_logout_url(host: "acme.conectar.localhost") }

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
    assert_empty cookies[:session_token]
  end

  test "a session cookie of another tenant signs nobody in" do
    use_other_tenant_session_cookie

    get tenant_root_url(host: "acme.conectar.localhost")

    assert_redirected_to tenant_login_url(host: "acme.conectar.localhost")
    assert_empty cookies[:session_token]
  end

  test "redirects an authenticated user to the tenant home" do
    post tenant_login_url, params: { email: platform_users(:one).email, password: "password" }

    get tenant_login_url(host: "acme.conectar.localhost")

    assert_redirected_to tenant_root_url(host: "acme.conectar.localhost")
  end

  test "does not serve login when the tenant sqlite exists without success" do
    Tenancy::Record.create_tenant("pendingorg")
    host! "pendingorg.conectar.localhost"

    get tenant_login_url

    assert_response :not_found
  end

  test "with the password off the login has no form and no route opens a session with it" do
    set_authentication(password_enabled: false)

    get tenant_login_path
    assert_select "input[name=password]", false
    assert_select "input[name=email]", false
    assert_select "a[href=?]", new_tenant_password_path, false
    assert_select "a[href=?]", new_tenant_session_email_code_path, text: "Get a code by email"
    assert_select "div[role=separator]", false

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Session.count } } do
      post tenant_login_path, params: { email: platform_users(:one).email, password: "password" }
    end
    assert_response :not_found
    assert_nil cookies[:session_token]

    get new_tenant_password_path
    assert_response :success
  end

  test "with only Google on, the login offers only Google" do
    configure_google
    set_authentication(google_enabled: true)
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.find_by!(email: platform_users(:one).email).identities.create!(provider: "google_oauth2", uid: "sub-1")
    end
    set_authentication(password_enabled: false, email_code_enabled: false)

    get tenant_login_path

    assert_select "form[action=?] button", tenant_google_sign_in_path, text: "Continue with Google"
    assert_select "input[name=password]", false
    assert_select "a[href=?]", new_tenant_session_email_code_path, false
    assert_select "a[href=?]", tenant_signup_path, false
  end

  test "the login offers Create account only while a way to sign up is open and the plan has room" do
    get tenant_login_path
    assert_select "a[href=?]", tenant_signup_path, false

    set_authentication(sign_up_enabled: true)
    get tenant_login_path
        assert_select "div", text: /No account here\? +Create account/
    assert_select "a[href=?]", tenant_signup_path, text: "Create account"
    assert_select "div", text: "Your account here belongs to this environment. The portal one is another.", count: 0

    with_mail_unconfigured do
      get tenant_login_path
      assert_select "a[href=?]", tenant_signup_path, false

      configure_google
      set_authentication(google_enabled: true)
      get tenant_login_path
      assert_select "a[href=?]", tenant_signup_path, text: "Create account"
    end

    Tenancy::Record.with_tenant("acme") do
      (Organizations::User::PLAN_LIMIT - Organizations::User.count).times do |index|
        Organizations::User.create!(first_name: "Fill", last_name: index.to_s, email: "fill#{index}@example.com")
      end
    end
    get tenant_login_path
    assert_select "a[href=?]", tenant_signup_path, false
  end

  test "the tenant does not offer or run Google sign-in" do
    configure_google
    mock_google(sub: "sub-1", email: platform_users(:one).email)

    get tenant_login_url
    assert_select "form[action='/auth/google_oauth2']", false
    post "/auth/google_oauth2"
    assert_response :not_found
    get "/auth/google_oauth2/callback"
    assert_response :not_found
    get "/auth/failure"
    assert_response :not_found
    get "/api/account"
    assert_response :unauthorized
  end

  private
  def set_authentication(**values)
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:authentication].update(**values) }
  end
end
