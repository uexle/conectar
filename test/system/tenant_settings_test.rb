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
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "owner toggles a scheme and member does not see settings" do
    sign_in_tenant
    page.current_window.resize_to(1280, 800)
    click_on "Settings"
    assert_text "API access"
    assert_field "JWT", checked: true
    assert_field "HTTP Basic", checked: true
    page.save_screenshot(Rails.root.join("tmp/screenshots/cp8/settings-desktop.png"))

    page.current_window.resize_to(390, 844)
    find("label", text: "HTTP Basic").click
    click_on "Save"
    assert_text "Settings updated."
    assert_field "HTTP Basic", checked: false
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
    find("label", text: "HTTP Basic").click
    find("label", text: "JWT").click
    click_on "Save"
    assert_text "Settings updated."
    assert_field "JWT", checked: false
    assert_field "HTTP Basic", checked: true
    visit tenant_settings_path
    assert_field "JWT", checked: false

    find("label", text: "JWT").click
    click_on "Save"
    assert_text "Settings updated."
    assert_field "JWT", checked: true

    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password"
      )
    end
    click_on "Log out"
    sign_in_tenant "member@example.com"

    assert_current_path tenant_root_path
    assert_text "You do not have access to a project yet."
    assert_no_link "Settings"
    visit tenant_settings_path
    assert_text "You do not have access to this page."
  end
end
