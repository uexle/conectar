require "application_system_test_case"

class AccountCredentialsTest < ApplicationSystemTestCase
  setup do
    @previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
  end

  teardown { ActiveJob::Base.queue_adapter = @previous_adapter }

  # The account never had a password: it enters by email code, which also counts as a fresh proof
  # of identity for defining the first password.
  test "an account without a password defines one, logs out and logs in with it" do
    Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", email_verified_at: Time.current)
    visit login_path
    sign_in_with_email_code "ada@example.com"
    assert_current_path dashboard_path

    visit account_path
    assert_text "Set a password"
    assert_no_field "Current password"

    fill_labeled "New password", with: "a-new-password"
    fill_labeled "Confirm password", with: "a-new-password"
    submit_form "Save"
    assert_text "Account updated"
    assert_field "Current password"

    find("aside button[aria-haspopup=menu]", text: "Ada Lovelace").click
    activate_nav "Log out"
    assert_current_path login_path

    visit login_path
    fill_labeled "Email", with: "ada@example.com"
    fill_labeled "Password", with: "a-new-password"
    activate "Log in"
    assert_current_path dashboard_path
  end
end
