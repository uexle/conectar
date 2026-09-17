require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "new" do
    get new_password_url
    assert_response :success
    assert_select "nav", false
    assert_select "img[alt=?]", "conectar"
    assert_select "title", text: "Reset your password · conectar"
    assert_select "h1", false
  end

  test "create" do
    post password_url, params: { email: @platform_user.email }
    assert_enqueued_email_with PasswordsMailer, :reset, args: [ @platform_user ]
    assert_redirected_to new_password_url

    follow_redirect!
    assert_select ".toast.toast-top.toast-center [data-flash=notice]", /reset instructions sent/
    assert_select ".toast [data-controller=toast] button[data-action='toast#dismiss']"
  end

  test "create for an unknown user redirects but sends no mail" do
    post password_url, params: { email: "missing-user@example.com" }
    assert_enqueued_emails 0
    assert_redirected_to new_password_url

    follow_redirect!
    assert_select ".toast.toast-top.toast-center [data-flash=notice]", /reset instructions sent/
  end

  test "edit" do
    get edit_password_url(@platform_user.password_reset_token)
    assert_response :success
  end

  test "edit with invalid password reset token" do
    get edit_password_url("invalid token")
    assert_redirected_to new_password_url

    follow_redirect!
    assert_select ".toast.toast-top.toast-center [data-flash=alert]", /reset link is invalid/
  end

  test "update" do
    assert_changes -> { @platform_user.reload.password_digest } do
      put update_password_url(@platform_user.password_reset_token), params: { password: "new", password_confirmation: "new" }
      assert_redirected_to login_url
    end

    follow_redirect!
    assert_select ".toast.toast-top.toast-center [data-flash=notice]", /Password has been reset/
  end

  test "update with non matching passwords" do
    token = @platform_user.password_reset_token
    assert_no_changes -> { @platform_user.reload.password_digest } do
      put update_password_url(token), params: { password: "no", password_confirmation: "match" }
      assert_redirected_to edit_password_url(token)
    end

    follow_redirect!
    assert_select ".toast.toast-top.toast-center [data-flash=alert]", /doesn't match/
  end
end
