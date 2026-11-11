require "test_helper"

class Portal::SessionsControllerTest < ActionDispatch::IntegrationTest
  include ActionCable::TestHelper

  setup { @platform_user = platform_users(:one) }

  test "new" do
    get login_url
    assert_response :success
    assert_select "title", "Log in · conectar"
    assert_select "section[aria-labelledby=?] h1#auth-card-title", "auth-card-title", count: 1, text: "Log in"
    assert_select "p", text: "Use the email of your conectar account."
    assert_select "form[action=?]", login_path do
      assert_select "input[name=email][type=email][autocomplete=username]"
      assert_select "input[name=password][type=password][autocomplete=current-password]"
      assert_select "a[href=?]", new_password_path, text: "Forgot password"
      assert_select "button[type=submit]", "Log in"
    end
    assert_select "a[href=?]", new_session_email_code_path, text: "Get a code by email"
    assert_select "form[action='/auth/google_oauth2']", false # Google unconfigured here; IdentitySessionsControllerTest offers it
    assert_select "a[href=?]", signup_path, text: "Create account"
    assert_select "[role=alert]", false
    assert_select "[role=note]", false
  end

  test "new without configured mail shows no warning and keeps the links" do
    with_mail_unconfigured do
      get login_url

      assert_response :success
      assert_select "[role=note]", false
      assert_select "a[href=?]", new_session_email_code_path
      assert_select "a[href=?]", signup_path
      assert_select "form[action=?]", login_path
    end
  end

  test "create with valid credentials" do
    post login_url, params: { email: @platform_user.email, password: "password" }

    assert_redirected_to dashboard_url
    assert cookies[:session_token]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "create applies the stored appearance theme" do
    @platform_user.update!(appearance: "dark")

    post login_url, params: { email: @platform_user.email, password: "password" }
    follow_redirect!

    assert_response :success
    assert_select "html[data-theme=?]", "conectar-dark"
  end

  test "create with invalid credentials" do
    post login_url, params: { email: @platform_user.email, password: "wrong" }

    assert_redirected_to login_url
    assert_nil cookies[:session_token]
    follow_redirect!
    assert_select "[role=alert]", "Incorrect email or password."
    assert_select "[data-flash]", false
  end

  test "create answers the same for a wrong password and an unknown email" do
    answers = [ @platform_user.email, "nobody@example.com" ].map do |email|
      reset!
      host! "conectar.localhost"
      post login_url, params: { email:, password: "wrong" }
      status, location, flashed = response.status, response.location, flash.to_hash
      follow_redirect!
      [ status, location, flashed, response.body.gsub(/nonce="[^"]*"|csp-nonce" content="[^"]*"|name="authenticity_token" value="[^"]*"|csrf-token" content="[^"]*"/, "") ]
    end

    assert_equal answers.first, answers.last
  end

  test "create refuses the eleventh attempt from the same ip" do
    with_rate_limit_cache do
      10.times { post login_url, params: { email: @platform_user.email, password: "wrong" } }

      post login_url, params: { email: @platform_user.email, password: "password" }

      assert_redirected_to login_url
      assert_nil cookies[:session_token]
      follow_redirect!
      assert_select "#toasts [data-flash=alert]", "Too many attempts. Wait a few minutes and try again."
    end
  end

  test "create with an account that has no password fails like a wrong password" do
    Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")

    post login_url, params: { email: @platform_user.email, password: "wrong" }
    wrong_password = flash.to_hash

    post login_url, params: { email: "nopass@example.com", password: "wrong" }

    assert_redirected_to login_url
    assert_equal wrong_password, flash.to_hash
    assert_nil cookies[:session_token]
  end

  test "destroy" do
    sign_in_as(@platform_user)

    assert_broadcast_on("action_cable/#{@platform_user.to_gid_param}", type: "disconnect", reconnect: true) { delete logout_url }

    assert_redirected_to login_url
    assert_empty cookies[:session_token]
  end

  test "redirects an authenticated user to the dashboard" do
    sign_in_as(@platform_user)

    get login_url

    assert_redirected_to dashboard_url
  end

  test "does not start a session when an authenticated user posts login" do
    sign_in_as(@platform_user)

    assert_no_difference -> { Platform::Session.count } do
      post login_url, params: { email: @platform_user.email, password: "password" }
    end

    assert_redirected_to dashboard_url
  end

  test "does not serve login on a tenant host" do
    get "http://acme.conectar.localhost/login"

    assert_response :not_found
  end

  test "expired absolute ttl clears the cookie and redirects to login" do
    sign_in_as(@platform_user)
    session = Current.session
    session.update_columns(created_at: 15.days.ago, last_seen_at: Time.current)

    get dashboard_url

    assert_redirected_to login_url
    assert_empty cookies[:session_token]
    assert_nil Platform::Session.find_by(id: session.id)
  end

  test "expired idle clears the cookie and redirects to login" do
    sign_in_as(@platform_user)
    Current.session.update_columns(created_at: 1.day.ago, last_seen_at: 8.days.ago)

    get dashboard_url

    assert_redirected_to login_url
    assert_empty cookies[:session_token]
  end

  test "live session records activity" do
    sign_in_as(@platform_user)
    session = Current.session
    session.update_columns(last_seen_at: 2.minutes.ago)
    before = session.last_seen_at

    get dashboard_url

    assert_response :success
    assert session.reload.last_seen_at > before
  end
end
