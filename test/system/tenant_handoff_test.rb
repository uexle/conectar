require "application_system_test_case"

class TenantHandoffSystemTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    @creator = platform_users(:one).verify_email!
    provision_organization(@creator, "acme")
  end

  teardown { destroy_tenant "acme" }

  test "the creator opens the ready environment in a new tab without logging in again" do
    visit login_path
    fill_labeled "Email", with: @creator.email
    fill_labeled "Password", with: "password"
    activate "Log in"
    assert_current_path dashboard_path

    tenant_tab = window_opened_by { click_button("Open environment") }
    within_window tenant_tab do
      assert_current_path "/"
      assert_equal "acme.conectar.localhost", URI.parse(current_url).host
      assert_no_field "Password"
      assert_selector "#tenant-home h1", text: "One"
    end

    assert_current_path dashboard_path
  end
end
