require "application_system_test_case"

class TenantGoogleConnectSystemTest < ApplicationSystemTestCase
  include GoogleTestHelper

  self.use_transactional_tests = false

  setup do
    configure_google
    @creator = platform_users(:one).verify_email!
    provision_organization(@creator, "acme")
    Tenancy::Record.with_tenant("acme") { Organizations::Setting[:authentication].update(google_enabled: true) }
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "a signed-in member connects Google in Account, then signs in with it and disconnects it" do
    sign_in_tenant
    mock_google(sub: "sub-1", email: "other@example.com", email_verified: false)
    visit tenant_account_path(section: "account-security")
    within("#account-google") { press "Connect Google" }

    assert_current_path(/\/account/)
    assert_equal "acme.conectar.localhost", URI.parse(current_url).host
    assert_text "Google connected"
    assert_selector "#account-google", text: "Connected"

    within("#account-google") { press "Disconnect" }
    assert_text "Google disconnected"
    assert_selector "#account-google", text: "Not connected"
  end
end
