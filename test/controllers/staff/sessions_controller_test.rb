require "test_helper"

class Staff::SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "new" do
    get staff_login_url

    assert_response :success
    assert_select "form"
    assert_select "a[href*=signup]", false
    assert_select "a[href*=password]", false
  end

  test "create with staff credentials" do
    post staff_login_url, params: { email: platform_users(:staff).email, password: "password" }

    assert_redirected_to staff_root_url(host: "admin.conectar.localhost")
    assert cookies[:session_token]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "create with a portal user is rejected" do
    post staff_login_url, params: { email: platform_users(:one).email, password: "password" }

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
    assert_nil cookies[:session_token]
  end

  test "create with invalid credentials" do
    post staff_login_url, params: { email: platform_users(:staff).email, password: "wrong" }

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
    assert_nil cookies[:session_token]

    follow_redirect!
    assert_select "[data-flash=alert]"
  end

  test "destroy" do
    sign_in_as platform_users(:staff)

    delete staff_logout_url

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
    assert_empty cookies[:session_token]
  end

  test "redirects an authenticated staff user to the staff home" do
    sign_in_as(platform_users(:staff))

    get staff_login_url

    assert_redirected_to staff_root_url(host: "admin.conectar.localhost")
  end

  test "does not serve staff login on a tenant host" do
    get "http://acme.conectar.localhost/login"

    assert_response :not_found
  end
end
