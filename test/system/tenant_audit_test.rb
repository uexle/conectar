require "application_system_test_case"

class TenantAuditTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    FileUtils.mkdir_p Rails.root.join("tmp/screenshots/180")
  end

  teardown do
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "owner changes the permissions of a role and finds the event in the audit trail" do
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Auditor") }
    sign_in_tenant
    page.current_window.resize_to(1280, 900)

    visit edit_tenant_role_path(role)
    page.execute_script("arguments[0].click()", find_field("General audit read"))
    assert_field "General audit read", checked: true
    submit_form "Save"
    assert_text "Updated"

    activate_nav "Audit"
    assert_current_path tenant_audit_events_path
    assert_text "Role permissions changed"
    assert_text "Auditor"
    page.save_screenshot(Rails.root.join("tmp/screenshots/180/audit-desktop.png"))

    page.execute_script("arguments[0].click()", find("tr", text: "Role permissions changed").first("td"))
    assert_text "audit:read"
    assert_text "One User (#{platform_users(:one).email})"
    page.execute_script("document.querySelector('main .sr-only').scrollIntoView({block: 'center'})")
    page.save_screenshot(Rails.root.join("tmp/screenshots/180/audit-show-desktop.png"))

    page.current_window.resize_to(390, 844)
    visit tenant_audit_events_path
    assert_text "Role permissions changed"
    page.save_screenshot(Rails.root.join("tmp/screenshots/180/audit-mobile.png"))

    page.current_window.resize_to(1280, 900)
    activate_nav "Emails"
    assert_current_path tenant_emails_path
    page.save_screenshot(Rails.root.join("tmp/screenshots/180/emails-sibling.png"))
    activate_nav "Roles"
    assert_text "Auditor"
    page.save_screenshot(Rails.root.join("tmp/screenshots/180/roles-sibling.png"))
  end
end
