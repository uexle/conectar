require "test_helper"

class Portal::SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "new" do
    get login_url
    assert_response :success
    assert_select "h1", count: 1
    assert_select "form"
    assert_select "a[href=?]", signup_path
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
  end

  test "create refuses the eleventh attempt from the same ip" do
    with_rate_limit_cache do
      10.times { post login_url, params: { email: @platform_user.email, password: "wrong" } }

      post login_url, params: { email: @platform_user.email, password: "password" }

      assert_redirected_to login_url
      assert_nil cookies[:session_token]
      follow_redirect!
      assert_select ".toast [data-flash=alert]", I18n.t("flash.rate_limited")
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

    delete logout_url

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
