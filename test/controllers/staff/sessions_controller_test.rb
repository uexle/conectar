require "test_helper"

class Staff::SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { host! "admin.conectar.localhost" }

  test "new" do
    get staff_login_url

    assert_response :success
    assert_select "section p", text: "Administration" do
      assert_select "svg"
    end
    assert_select "h1", "Log in"
    assert_select "p", text: "Access for the conectar team."
    assert_select "form[action=?] button[type=submit]", staff_login_path, text: "Log in"
    assert_select "p, div", text: "No code, Google or sign up here."
    assert_select "a[href*=signup]", false
    assert_select "a[href*=password]", false
    assert_select "a[href*=code]", false
    assert_select "form[action*=identity]", false
  end

  test "create with staff credentials" do
    post staff_login_url, params: { email: platform_users(:staff).email, password: "password" }

    assert_redirected_to staff_root_url(host: "admin.conectar.localhost")
    assert cookies[:session_token]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "create with a portal user is rejected like a wrong password" do
    post staff_login_path, params: { email: platform_users(:staff).email, password: "wrong" }
    wrong_password = [ response.status, response.location, flash.to_hash ]

    post staff_login_path, params: { email: platform_users(:one).email, password: "password" }

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
    assert_equal wrong_password, [ response.status, response.location, flash.to_hash ]
    assert_nil cookies[:session_token]
  end

  test "create with invalid credentials" do
    post staff_login_url, params: { email: platform_users(:staff).email, password: "wrong" }

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
    assert_nil cookies[:session_token]

    follow_redirect!
    assert_select "[role=alert]", "Incorrect email or password."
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
