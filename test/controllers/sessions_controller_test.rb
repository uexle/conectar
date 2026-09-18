require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "new" do
    get new_session_url
    assert_response :success
  end

  test "create with valid credentials" do
    post session_url, params: { email: @platform_user.email, password: "password" }

    assert_redirected_to root_url
    assert cookies[:session_token]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "create with invalid credentials" do
    post session_url, params: { email: @platform_user.email, password: "wrong" }

    assert_redirected_to new_session_url
    assert_nil cookies[:session_token]
  end

  test "destroy" do
    sign_in_as(@platform_user)

    delete session_url

    assert_redirected_to new_session_url
    assert_empty cookies[:session_token]
  end
end
