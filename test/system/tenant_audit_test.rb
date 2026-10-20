require "application_system_test_case"

class TenantAuditTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "owner changes the permissions of a role and finds the event in the audit trail" do
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Auditor") }
    sign_in_tenant

    visit edit_tenant_role_path(role)
    page.execute_script("arguments[0].click()", find_field("General audit read"))
    assert_field "General audit read", checked: true
    submit_form "Save"
    assert_text "Updated"

    activate_nav "Audit"
    assert_current_path tenant_audit_events_path
    assert_text "Role permissions changed"
    assert_text "Auditor"

    page.execute_script("arguments[0].click()", find("tr", text: "Role permissions changed").first("td"))
    assert_text "audit:read"
    assert_text "One User (#{platform_users(:one).email})"
  end
end
