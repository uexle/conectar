require "test_helper"

class Portal::PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup { @platform_user = platform_users(:one) }

  test "new" do
    get new_password_url
    assert_response :success
    assert_select "nav", false
    assert_select "img[alt=?]", "conectar"
    assert_select "title", text: "Reset your password · conectar"
    assert_select "h1", count: 1, text: "Reset your password"
  end

  test "create" do
    perform_enqueued_jobs do
      post password_url, params: { email: @platform_user.email }
    end
    assert_redirected_to new_password_url
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ @platform_user.email ], mail.to
    assert_match %r{/password/.+/edit}, mail.body.encoded

    follow_redirect!
    assert_select ".toast.toast-top.toast-center [data-flash=notice]", /reset instructions sent/
    assert_select ".toast [data-controller=toast] button[data-action='toast#dismiss']"
  end

  test "create for an account without a password sends the set-password link and answers the same" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com", email_verified_at: Time.current)

    perform_enqueued_jobs { post password_url, params: { email: user.email } }

    assert_redirected_to new_password_url
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ user.email ], mail.to
    assert_equal "Set your password", mail.subject
    assert_match %r{/password/.+/edit}, mail.body.encoded
    follow_redirect!
    assert_select ".toast [data-flash=notice]", /reset instructions sent/
  end

  test "edit for an account without a password is the set-password form" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")

    get edit_password_url(user.password_reset_token)

    assert_select "title", text: "Set your password · conectar"
    assert_select "h1", count: 1, text: "Set your password"
    get edit_password_url(@platform_user.password_reset_token)
    assert_select "title", text: "Choose a new password · conectar"
    assert_select "h1", count: 1, text: "Choose a new password"
  end

  test "update sets the first password, verifies the email and revokes sessions" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    user.sessions.create!

    put update_password_url(user.password_reset_token), params: { password: "new-password", password_confirmation: "new-password" }

    assert_redirected_to login_url
    assert user.reload.authenticate("new-password")
    assert_predicate user, :email_verified?
    assert_equal 0, user.sessions.count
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

  test "a reset link works once" do
    token = @platform_user.password_reset_token
    put update_password_url(token), params: { password: "new", password_confirmation: "new" }

    put update_password_url(token), params: { password: "again", password_confirmation: "again" }

    assert_redirected_to new_password_url
    assert @platform_user.reload.authenticate("new")
  end

  test "update" do
    @platform_user.sessions.create!
    @platform_user.sessions.create!

    assert_changes -> { @platform_user.reload.password_digest } do
      put update_password_url(@platform_user.password_reset_token), params: { password: "new", password_confirmation: "new" }
      assert_redirected_to login_url
    end

    assert_equal 0, @platform_user.sessions.count
    follow_redirect!
    assert_select ".toast.toast-top.toast-center [data-flash=notice]", /Password has been reset/
  end


  test "update verifies the email" do
    assert_not_predicate @platform_user, :email_verified?

    put update_password_url(@platform_user.password_reset_token), params: { password: "new", password_confirmation: "new" }

    assert_predicate @platform_user.reload, :email_verified?
  end

  test "update that fails keeps the email unverified" do
    put update_password_url(@platform_user.password_reset_token), params: { password: "no", password_confirmation: "match" }

    assert_not_predicate @platform_user.reload, :email_verified?
  end

  test "redirects an authenticated user away from the reset flow" do
    sign_in_as(@platform_user)
    token = @platform_user.password_reset_token

    get new_password_url
    assert_redirected_to dashboard_url

    assert_no_changes -> { @platform_user.reload.password_digest } do
      put update_password_url(token), params: { password: "new", password_confirmation: "new" }
    end
    assert_redirected_to dashboard_url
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
