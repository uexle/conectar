require "application_system_test_case"

class TenantSettingsTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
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
    activate_nav "Settings"
    assert_selector "h1", text: "Environment settings"
    assert_field "Token (JWT)", checked: true
    assert_field "Basic", checked: true

    page.current_window.resize_to(390, 844)
    assert_selector :link_or_button, "Open navigation"
    toggle_labeled "Basic"
    submit_form "Save API"
    assert_text "Settings updated"
    assert_field "Basic", checked: false
    activate_nav "Close"
    activate_nav "Open navigation"
    assert_link "Settings"
    visit tenant_account_path
    assert_text "Account"

    page.current_window.resize_to(1280, 800)
    activate_nav "Settings"
    toggle_labeled "Basic"
    toggle_labeled "Token (JWT)"
    submit_form "Save API"
    assert_text "Settings updated"
    assert_field "Token (JWT)", checked: false
    assert_field "Basic", checked: true
    visit tenant_settings_path
    assert_field "Token (JWT)", checked: false

    toggle_labeled "Token (JWT)"
    submit_form "Save API"
    assert_text "Settings updated"
    assert_field "Token (JWT)", checked: true

    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password"
      )
    end
    find("aside button[aria-haspopup=menu]", text: "One User").click
    activate_nav "Log out"
    sign_in_tenant "member@example.com"

    assert_current_path tenant_root_path
    assert_text "You do not have access to a project yet."
    assert_no_link "Settings"
    visit tenant_settings_path
    assert_selector "h1", text: "Not allowed"
  end
end
