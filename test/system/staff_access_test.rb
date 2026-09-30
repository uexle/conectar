require "application_system_test_case"

class StaffAccessTest < ApplicationSystemTestCase
  setup do
    Capybara.app_host = "http://admin.conectar.localhost"
    self.default_url_options = { host: "admin.conectar.localhost" }
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
  end

  test "staff signs in on admin and sees the placeholder" do
    visit staff_login_path
    fill_in "Email", with: platform_users(:staff).email
    fill_in "Password", with: "password"
    click_on "Log in"

    assert_text "A summary of what matters will appear here."
    assert_current_path staff_root_path
    assert_no_selector "h1"
    within "aside" do
      assert_link "Home", href: staff_root_path
      assert_link "Organizations", href: staff_organizations_path
      assert_link "Account", href: staff_account_path
      assert_text "Staff Admin"
      assert_text "Staff"
    end
  end

  test "portal user cannot sign in on admin" do
    visit staff_login_path
    fill_in "Email", with: platform_users(:one).email
    fill_in "Password", with: "password"
    click_on "Log in"

    assert_current_path staff_login_path
    assert_selector "[data-flash=alert]", text: /Try another email address or password/
  end
end
