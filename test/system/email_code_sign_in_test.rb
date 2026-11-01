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

  test "sign up with a password, create the environment and enter the tenant by code" do
    visit signup_path
    assert_field "First name"
    fill_labeled "First name", with: "Ada"
    fill_labeled "Last name", with: "Lovelace"
    fill_labeled "Email", with: EMAIL
    fill_labeled "Password", with: "secret123"
    fill_labeled "Confirm password", with: "secret123"
    press "Create account"

    assert_text "Check your email"
    type_code wait_for_code

    assert_no_text "Check your email"
    assert_current_path dashboard_path
    visit organization_path
    fill_labeled "Display name", with: "Code Journey"
    fill_labeled "Slug", with: SLUG
    # Provisioning runs here, not in the server thread: only the mail needs the inline queue. Its
    # broadcasts go out once it is done (creating the tenant swaps the platform connection of the
    # whole process for a moment), and the page already open shows the result without a new visit.
    ActiveJob::Base.queue_adapter = :test
    submit_main "Create environment"
    assert_text "Requested"
    assert_selector "turbo-cable-stream-source[channel=OrganizationProvisioningChannel][connected]", visible: :all
    Platform::ProvisionTenantJob.perform_now(Platform::Organization.find_by!(slug: SLUG))
    broadcasts = ActiveJob::Base.queue_adapter.enqueued_jobs.select { |job| job["job_class"] == "Turbo::Streams::BroadcastStreamJob" }
    assert_not_empty broadcasts
    broadcasts.each { |job| ActiveJob::Base.execute(job) }
    ActiveJob::Base.queue_adapter = :inline
    assert_text "Your environment is ready."
    assert_link "Open", href: %r{\Ahttp://#{SLUG}\.conectar\.localhost}

    Capybara.app_host = "http://#{SLUG}.conectar.localhost"
    self.default_url_options = { host: "#{SLUG}.conectar.localhost" }
    visit tenant_login_path
    sign_in_with_email_code EMAIL
    assert_no_current_path %r{/login}
  end
end
