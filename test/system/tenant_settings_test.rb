require "application_system_test_case"

class TenantSettingsTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    FileUtils.mkdir_p Rails.root.join("tmp/screenshots/cp8")
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "owner toggles a scheme and member does not see settings" do
    visit tenant_login_path
    fill_in "Email", with: platform_users(:one).email
    fill_in "Password", with: "password"
    click_on "Log in"

    page.current_window.resize_to(1280, 800)
    click_on "Settings"
    assert_text "API access"
    assert_field "JWT", checked: true
    assert_field "HTTP Basic", checked: true
    page.save_screenshot(Rails.root.join("tmp/screenshots/cp8/settings-desktop.png"))

    page.current_window.resize_to(390, 844)
    uncheck "HTTP Basic"
    click_on "Save"
    assert_field "HTTP Basic", checked: false
    assert_text "Settings updated."
    page.save_screenshot(Rails.root.join("tmp/screenshots/cp8/settings-mobile.png"))
    click_on "Close"
    click_on "Open sidebar"
    assert_link "Settings"
    page.save_screenshot(Rails.root.join("tmp/screenshots/cp8/settings-mobile-nav.png"))
    visit tenant_account_path
    assert_text "Account"
    page.save_screenshot(Rails.root.join("tmp/screenshots/cp8/account-mobile.png"))

    page.current_window.resize_to(1280, 800)
    click_on "Settings"
    check "HTTP Basic"
    uncheck "JWT"
    click_on "Save"
    assert_field "JWT", checked: false
    assert_field "HTTP Basic", checked: true
    visit tenant_settings_path
    assert_field "JWT", checked: false

    check "JWT"
    click_on "Save"
    assert_field "JWT", checked: true

    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password"
      )
    end
    click_on "Log out"
    fill_in "Email", with: "member@example.com"
    fill_in "Password", with: "password"
    click_on "Log in"

    assert_current_path tenant_root_path
    assert_text "You do not have access to a project yet."
    assert_no_link "Settings"
    visit tenant_settings_path
    assert_text "You do not have access to this page."
  end
end
