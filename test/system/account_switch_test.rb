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
    # Each frame, the bar's value and whether the page swap is still on screen.
    page.execute_script(<<~JS)
      window.barFrames = []
      const frame = () => {
        const bar = document.querySelector("#provisioning-progress progress")
        const number = document.querySelector("#provisioning-progress [data-progress-part=value]")?.textContent
        if (bar) window.barFrames.push([ bar.value, Boolean(document.activeViewTransition), number ])
        if (window.barFrames.length < 120) requestAnimationFrame(frame)
      }
      requestAnimationFrame(frame)
    JS
    submit_main "Create environment"
    assert_selector STREAM_CONNECTED, visible: :all
    # The bar holds 0 while the page moves in, and only then glides to the queue's 10%.
    assert_eventually("the bar never reached 10") { page.evaluate_script("window.barFrames.some(([ value ]) => value === 10)") }
    frames = page.evaluate_script("window.barFrames")
    assert_equal 0, frames.first.first
    assert frames.any? { |_value, moving| moving }, "no page swap was seen"
    assert frames.select { |_value, moving| moving }.all? { |value, _moving, number| value.zero? && number == "0%" }, "the bar moved during the swap: #{frames.inspect}"
    # The number says what the bar shows.
    assert frames.all? { |value, _moving, number| number == "#{value}%" }, frames.inspect

    organization = Platform::Organization.find_by!(slug: SLUGS.second)
    organization.update!(status: "processing", provisioning_phase: "database")
    deliver_broadcasts
    assert_selector "li[data-phase=database][aria-current=step]"
    %w[ structure project ].each do |phase|
      organization.update!(provisioning_phase: phase)
      deliver_broadcasts
      assert_selector "li[data-phase=#{phase}][aria-current=step]"
    end
    # The beats of the finale, and whether the ready phase showed its check in each.
    page.execute_script(<<~JS)
      window.finaleBeats = []
      const root = document.getElementById("provisioning-status")
      new MutationObserver(() => {
        const check = root.querySelector("li[data-phase=ready] svg")
        const part = (name) => root.querySelector(`[data-progress-part=${name}]`)?.textContent
        window.finaleBeats.push([ root.dataset.finale, Boolean(check?.checkVisibility()), root.querySelector("progress")?.value, part("value"), part("label") ])
      }).observe(root, { attributes: true, attributeFilter: [ "data-finale" ] })
    JS
    organization.update!(status: "success")
    deliver_broadcasts
    # The finished checklist held for a moment (finale), then the card rose in where it was.
    assert_selector "#provisioning-status[data-finale=done] #environment-card[data-variant=welcome] h2", text: "Switch Second"
    assert_selector "#provisioning-status li[data-phase=ready][data-phase-state=done]", visible: :hidden
    # First the phase that ran ends (bar at 80), then the ready one is checked and the bar fills.
    assert_equal [ [ "closing", false, 80, "80%", "First project, Owners and Members" ],
                   [ "playing", true, 100, "100%", "Ready to sign in" ],
                   [ "done", false, 100, "100%", "Ready to sign in" ] ], page.evaluate_script("window.finaleBeats")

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
