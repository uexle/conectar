require "application_system_test_case"

class TenantHandoffSystemTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    @creator = platform_users(:one).verify_email!
    provision_organization(@creator, "acme")
    @project_path = Tenancy::Record.with_tenant("acme") { tenant_project_path(Organizations::Project.first) }
  end

  teardown { destroy_tenant "acme" }

  test "the creator opens the ready environment in a new tab without logging in again" do
    original_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    visit login_path
    fill_labeled "Email", with: @creator.email
    fill_labeled "Password", with: "password"
    activate "Log in"
    assert_current_path dashboard_path

    tenant_tab = window_opened_by { click_button("Open environment") }
    within_window tenant_tab do
      assert_current_path @project_path
      assert_equal "acme.conectar.localhost", URI.parse(current_url).host
      assert_no_field "Password"
      assert_selector "main h1", text: "Acme"
    end

    assert_current_path dashboard_path
  ensure
    ActionController::Base.allow_forgery_protection = original_protection
  end
end
