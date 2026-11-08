require "application_system_test_case"

class AccountSwitchTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  SLUGS = %w[ switchfirst switchsecond ].freeze
  STREAM_CONNECTED = "turbo-cable-stream-source[channel=OrganizationProvisioningChannel][connected]".freeze

  setup do
    @previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    @first, @second = platform_users(:one, :two).each(&:verify_email!)
    Platform::Organization.register(platform_user: @first, name: "Switch First", slug: SLUGS.first)
  end

  teardown do
    ActiveJob::Base.queue_adapter = @previous_adapter
  end

  test "whoever signs in on the tab another user left follows the live phases without a reload" do
    visit login_path
    sign_in @first
    assert_selector STREAM_CONNECTED, visible: :all
    page.execute_script("window.sameDocument = true")

    page.execute_script("arguments[0].click()", first(:button, "Log out", visible: :all))
    assert_current_path login_path
    sign_in @second
    press "Continue"
    fill_labeled "Name", with: "Switch Second"
    # Plan → Environment is a step forward of the wizard: the page moves as one level deeper.
    assert_selector "html[data-nav=deeper]", visible: :all
    # Only the step moves: the greeting and the steps above it stay put.
    assert_equal %w[keep-setup-header keep-setup-steps], page.evaluate_script(
      "Array.from(document.querySelectorAll('[data-transition-keep]'), (element) => element.style.viewTransitionName)")
    fill_labeled "Address", with: SLUGS.second
    submit_main "Create environment"
    assert_selector STREAM_CONNECTED, visible: :all

    organization = Platform::Organization.find_by!(slug: SLUGS.second)
    organization.update!(status: "processing", provisioning_phase: "database")
    deliver_broadcasts
    assert_selector "li[data-phase=database][aria-current=step]"
    %w[ structure project ].each do |phase|
      organization.update!(provisioning_phase: phase)
      deliver_broadcasts
      assert_selector "li[data-phase=#{phase}][aria-current=step]"
    end
    organization.update!(status: "success")
    deliver_broadcasts
    # The finished checklist held for a moment (finale), then the card rose in where it was.
    assert_selector "#provisioning-status[data-finale=done] #environment-card[data-variant=welcome] h2", text: "Switch Second"
    assert_selector "#provisioning-status li[data-phase=ready][data-phase-state=done]", visible: :hidden

    assert page.evaluate_script("window.sameDocument"), "the tab reloaded"
  end

  private
  def sign_in(user)
    fill_labeled "Email", with: user.email
    fill_labeled "Password", with: "password"
    press "Log in"
    assert_current_path dashboard_path
  end

  # Runs the page refreshes waiting in the test queue (tests do not debounce them).
  def deliver_broadcasts
    adapter = ActiveJob::Base.queue_adapter
    broadcasts = adapter.enqueued_jobs.select { |job| job["job_class"] == "Turbo::Streams::BroadcastStreamJob" }
    assert_not_empty broadcasts
    adapter.enqueued_jobs -= broadcasts
    broadcasts.each { |job| ActiveJob::Base.execute(job) }
  end
end
