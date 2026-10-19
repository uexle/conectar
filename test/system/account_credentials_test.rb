require "application_system_test_case"

class AccountCredentialsTest < ApplicationSystemTestCase
  # Entering by email code arrives with #150; until then the session of an account that never had
  # a password is created directly, which is the state that login leaves behind.
  test "an account without a password defines one, logs out and logs in with it" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", email_verified_at: Time.current)
    sign_in_with_cookie(user)

    visit account_path
    assert_text "Set a password"
    assert_no_field "Current password"

    fill_labeled "New password", with: "a-new-password"
    fill_labeled "Confirm password", with: "a-new-password"
    submit_form "Save"
    assert_text "Account updated"
    assert_field "Current password"

    page.execute_script("arguments[0].click()", first(:link_or_button, "Log out", minimum: 1))
    assert_current_path login_path

    visit login_path
    fill_labeled "Email", with: "ada@example.com"
    fill_labeled "Password", with: "a-new-password"
    activate "Log in"
    assert_current_path dashboard_path
  end

  private
  def sign_in_with_cookie(user)
    session = user.sessions.create!
    jar = ActionDispatch::TestRequest.create.cookie_jar
    jar.signed[:session_token] = session.signed_id
    visit login_path
    page.driver.browser.manage.add_cookie(name: "session_token", value: jar[:session_token], path: "/")
  end
end
