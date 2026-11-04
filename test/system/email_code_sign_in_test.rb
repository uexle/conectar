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

  test "sign up, go through the setup wizard and enter the tenant by code" do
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
    within("#setup-plan") { assert_checked_field "Test · Free" }
    press "Continue"
    fill_labeled "Name", with: "Code Journey"
    fill_labeled "Address", with: SLUG
    # Provisioning runs here, not in the server thread: only the mail needs the inline queue. Its
    # broadcasts go out once each change is committed (creating the tenant swaps the platform
    # connection of the whole process for a moment), and the page already open follows them.
    ActiveJob::Base.queue_adapter = :test
    submit_main "Create environment"
    assert_selector "#provisioning-status[data-state=requested]"
    assert_selector "li[data-phase=received][aria-current=step]", text: "Request received"
    assert_selector "turbo-cable-stream-source[channel=OrganizationProvisioningChannel][connected]", visible: :all

    organization = Platform::Organization.find_by!(slug: SLUG)
    organization.update!(status: "processing", provisioning_phase: "database")
    deliver_broadcasts
    assert_selector "#provisioning-status[data-state=processing]"
    assert_selector "li[data-phase=database][aria-current=step]", text: "Environment database"

    # The job only takes a request still in the queue: hand it back without a broadcast.
    organization.update_columns(status: "requested", provisioning_phase: nil)
    Platform::ProvisionTenantJob.perform_now(organization.reload)
    deliver_broadcasts
    ActiveJob::Base.queue_adapter = :inline
    assert_selector "#environment-card[data-variant=welcome] h2", text: "Code Journey"
    assert_link "Open environment", href: %r{\Ahttp://#{SLUG}\.conectar\.localhost}

    Capybara.app_host = "http://#{SLUG}.conectar.localhost"
    self.default_url_options = { host: "#{SLUG}.conectar.localhost" }
    visit tenant_login_path
    sign_in_with_email_code EMAIL
    assert_no_current_path %r{/login}
  end

  private
  # Runs the page refreshes waiting in the test queue (tests do not debounce them).
  def deliver_broadcasts
    adapter = ActiveJob::Base.queue_adapter
    broadcasts = adapter.enqueued_jobs.select { |job| job["job_class"] == "Turbo::Streams::BroadcastStreamJob" }
    assert_not_empty broadcasts
    adapter.enqueued_jobs -= broadcasts
    broadcasts.each { |job| ActiveJob::Base.execute(job) }
  end
end
