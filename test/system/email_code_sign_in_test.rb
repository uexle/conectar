require "application_system_test_case"

class EmailCodeSignInTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  SLUG = "codejourney"
  EMAIL = "ada.codes@example.com"

  setup do
    @previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
    ActionMailer::Base.deliveries.clear
  end

  teardown do
    ActiveJob::Base.queue_adapter = @previous_adapter
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant SLUG
    Platform::Organization.where(slug: SLUG).delete_all
    Platform::User.where(email: EMAIL).destroy_all
    Platform::EmailCode.delete_all
  end

  test "sign up without a password, create the environment and enter the tenant by code" do
    visit signup_path
    assert_field "First name"
    fill_labeled "First name", with: "Ada"
    fill_labeled "Last name", with: "Lovelace"
    fill_labeled "Email", with: EMAIL
    press "Create account"

    assert_text "6-digit code sent to"
    fill_labeled "Code", with: wait_for_code
    press "Continue"

    assert_no_text "6-digit code sent to"
    assert_current_path dashboard_path
    visit organization_path
    fill_labeled "Display name", with: "Code Journey"
    fill_labeled "Slug", with: SLUG
    # Provisioning runs here, not in the server thread: only the mail needs the inline queue.
    ActiveJob::Base.queue_adapter = :test
    submit_main "Create environment"
    assert_text "Requested"
    Platform::ProvisionTenantJob.perform_now(Platform::Organization.find_by!(slug: SLUG))
    ActiveJob::Base.queue_adapter = :inline

    Capybara.app_host = "http://#{SLUG}.conectar.localhost"
    self.default_url_options = { host: "#{SLUG}.conectar.localhost" }
    ActionMailer::Base.deliveries.clear
    visit tenant_login_path
    press "Sign in with a code"
    assert_current_path new_tenant_session_email_code_path
    fill_labeled "Email", with: EMAIL
    press "Send code"

    assert_text "6-digit code sent to"
    fill_labeled "Code", with: wait_for_code
    press "Continue"

    assert_no_text "6-digit code sent to"
    assert_no_current_path %r{/login}
  end

  private
  def press(name)
    page.execute_script("arguments[0].click()", find(:link_or_button, name))
  end

  # The server thread runs the job inline: the mail shows up as soon as the submit is handled.
  def wait_for_code
    Timeout.timeout(Capybara.default_max_wait_time) do
      sleep 0.05 until ActionMailer::Base.deliveries.any?
    end
    delivered_code
  end

  def delivered_code
    ActionMailer::Base.deliveries.last.text_part.body.to_s[/\b\d{6}\b/]
  end
end
