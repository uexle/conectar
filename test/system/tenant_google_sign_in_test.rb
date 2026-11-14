require "application_system_test_case"

class TenantGoogleSignInSystemTest < ApplicationSystemTestCase
  include GoogleTestHelper

  self.use_transactional_tests = false

  setup do
    configure_google
    @creator = platform_users(:one).verify_email!
    provision_organization(@creator, "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "an administrator turns Google on in settings and a member then signs in with it" do
    visit tenant_login_path
    assert_no_button "Continue with Google"

    sign_in_tenant
    visit tenant_settings_path
    toggle_labeled "Sign in with Google"
    submit_form "Save authentication"
    assert_text "Settings updated"

    reset_to_visitor
    mock_google(sub: "sub-1", email: @creator.email)
    visit tenant_login_path
    press "Continue with Google"

    assert_no_current_path tenant_login_path
    assert_equal "acme.conectar.localhost", URI.parse(current_url).host
    assert_selector "main h1", text: "Acme"
  end

  test "with CSRF protection on, the apex entry forwards to Google and the member lands signed in" do
    ActionController::Base.allow_forgery_protection = true
    Tenancy::Record.with_tenant("acme") { Organizations::Setting[:authentication].update(google_enabled: true) }
    mock_google(sub: "sub-1", email: @creator.email)

    visit tenant_login_path
    press "Continue with Google"

    assert_current_path %r{\Ahttp://acme\.conectar\.localhost:\d+/(?!login)}, url: true
    assert_no_field "Email"
    assert_equal({ "method" => "google" }, Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.find_by!(action: "session.signed_in").metadata })
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "a Google account without a matching local account goes back to the login with a generic failure" do
    Tenancy::Record.with_tenant("acme") { Organizations::Setting[:authentication].update(google_enabled: true) }
    mock_google(sub: "sub-9", email: "nobody@example.com")

    visit tenant_login_path
    press "Continue with Google"

    assert_current_path tenant_login_path
    assert_text "Incorrect email or password."
    assert_equal 0, Tenancy::Record.with_tenant("acme") { Organizations::Identity.count }
  end

  private

  def reset_to_visitor
    Capybara.reset_sessions!
    Capybara.app_host = "http://acme.conectar.localhost"
  end
end
