require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "new" do
    get login_url
    assert_response :success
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
end
