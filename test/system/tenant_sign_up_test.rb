require "application_system_test_case"

class TenantSignUpTest < ApplicationSystemTestCase
  include GoogleTestHelper

  self.use_transactional_tests = false

  setup do
    configure_google
    @previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
    ActionMailer::Base.deliveries.clear
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    ActiveJob::Base.queue_adapter = @previous_adapter
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "the owner keeps a way in, opens sign up, and a visitor joins by email code" do
    sign_in_tenant
    visit tenant_settings_path
    toggle_labeled "Email and password"
    toggle_labeled "Email code"
    toggle_labeled "Sign in with Google"
    submit_form "Save authentication"
    assert_text "An owner of this environment would have no way to sign in."
    assert_equal [ true, true, false, false ], authentication.values_at(:password_enabled, :email_code_enabled, :google_enabled, :sign_up_enabled)

    visit tenant_settings_path
    toggle_labeled "Open sign up"
    submit_form "Save authentication"
    assert_text "Settings updated"
    assert_field "Open sign up", checked: true

    Capybara.reset_sessions!
    Capybara.app_host = "http://acme.conectar.localhost"
    visit tenant_login_path
    press "Create account"
    assert_current_path tenant_signup_path
    fill_labeled "First name", with: "Ada"
    fill_labeled "Last name", with: "Lovelace"
    fill_labeled "Email", with: "ada@example.com"
    fill_labeled "Password", with: "secret123"
    fill_labeled "Confirm password", with: "secret123"
    press "Create account"

    assert_text "Check your email"
    type_code wait_for_code
    assert_no_text "Check your email"
    assert_no_current_path tenant_login_path
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.find_by!(email: "ada@example.com")
      assert user.email_verified?
      assert_equal %w[ members ], user.groups.pluck(:identifier)
    end
  end

  test "a visitor signs up with Google from the sign-up screen" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::Setting[:authentication].update(google_enabled: true, sign_up_enabled: true)
    end
    mock_google(sub: "sub-new", email: "grace@example.com", given_name: "Grace", family_name: "Hopper")

    visit tenant_login_path
    press "Create account"
    assert_current_path tenant_signup_path
    press "Continue with Google"

    assert_no_current_path tenant_signup_path
    assert_equal "acme.conectar.localhost", URI.parse(current_url).host
    assert_no_text "We could not create your account with Google"
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.find_by!(email: "grace@example.com")
      assert_equal [ "sub-new" ], user.identities.pluck(:uid)
      assert_not user.password_set?
    end
  end

  private

  def authentication
    Tenancy::Record.with_tenant("acme") do
      Organizations::Setting.forget_loaded_values
      section = Organizations::Setting[:authentication]
      %i[ password_enabled email_code_enabled google_enabled sign_up_enabled ].index_with { section.public_send(it) }
    end
  end
end
