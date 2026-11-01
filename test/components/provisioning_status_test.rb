require "test_helper"

class ProvisioningStatusTest < ViewComponent::TestCase
  ORIGIN = "http://acme.conectar.localhost".freeze

  test "requested is the queue at the first phase, with cancel" do
    render_status(status: "requested")

    assert_selector "section#provisioning-status[data-state=requested] h2", text: "Request for Acme"
    assert_selector "[role=progressbar][aria-valuenow='10'][aria-label='Request received']"
    assert_selector "li[data-phase=received][aria-current=step]", text: "Request received"
    assert_selector "form[action='/cancel'][method=post] button[type=submit]", text: "Cancel request"
    assert_text "You can cancel only before creation starts."
  end

  test "processing marks the phases done, current and upcoming, with a growing percent" do
    percents = %w[ received database structure project ready ].map do |phase|
      render_status(status: "processing", provisioning_phase: phase)
      page.find("[role=progressbar]")["aria-valuenow"].to_i
    end

    assert_equal percents.sort, percents
    assert_equal percents.uniq, percents
    assert_equal ProvisioningStatus::PERCENT.keys, Platform::Organization::PROVISIONING_PHASES

    render_status(status: "processing", provisioning_phase: "structure")
    assert_equal %w[ done done current upcoming upcoming ], page.all("li[data-phase]").map { |li| li["data-phase-state"] }
    assert_selector "li[data-phase=structure] span.motion-safe\\:animate-spin[aria-hidden=true]"
    assert_selector "li[data-phase=database] .sr-only", text: "(done)"
    assert_selector "li[data-phase=structure] .sr-only", text: "(in progress)"
    assert_text "Creating Acme"
    assert_text "Creation has started: it can no longer be canceled."
    assert_no_selector "form"
  end

  test "canceling has no phases and no action" do
    render_status(status: "canceling")

    assert_selector "h2", text: "Canceling the request"
    assert_text "Creation will not start."
    assert_no_selector "[role=progressbar], ol, form, a, button"
  end

  test "a waiting retry is a disabled button with the minutes rounded up" do
    freeze_time do
      render_status(status: "error", retry_available_at: 41.minutes.from_now + 1.second)

      assert_selector "h2", text: "Could not create Acme"
      assert_selector "svg.text-ui-danger[aria-hidden=true]"
      assert_selector "button[disabled]", text: "Try again"
      retry_at = ((41.minutes.from_now + 1.second).to_f * 1000).round
      assert_selector "button[aria-describedby=provisioning-wait]"
      assert_selector "#provisioning-wait[data-controller=organization-status][data-organization-status-retry-at-value='#{retry_at}']"
      assert_selector "#provisioning-wait [data-organization-status-target=remaining]", text: "Available in 42 min"
      assert_no_selector "a"
    end
  end

  test "a canceled request waits with its own words" do
    render_status(status: "canceled", retry_available_at: 30.seconds.from_now)

    assert_selector "h2", text: "Request canceled"
    assert_selector "button[disabled]", text: "Request again"
    assert_selector "[data-organization-status-target=remaining]", text: "Available in 1 min"
  end

  test "a released retry links to the environment step" do
    render_status(status: "canceled", retry_available_at: 1.minute.ago)

    assert_selector "a#provisioning-retry[href='/retry']", text: "Request again"
    assert_no_selector "button[disabled]"
  end

  test "success shows the address to copy, Open in a new tab and the next steps" do
    render_status(status: "success")

    assert_selector "section[data-state=success] h2", text: "Acme is ready"
    assert_selector "input[readonly][value='#{ORIGIN}'][aria-label=Address]"
    assert_selector "a#provisioning-open[href='#{ORIGIN}'][target=_blank][rel~=noopener]", text: "Open Acme"
    assert_selector "h3", text: "After opening"
    assert_selector "li", count: 3
    assert_selector "li", text: /Bring a spreadsheet\s+wave 7/
    assert_no_selector "[role=progressbar], form"
  end

  test "speaks pt-BR" do
    I18n.with_locale(:"pt-BR") { render_status(status: "processing", provisioning_phase: "database") }

    assert_text "Criando Acme"
    assert_selector "[role=progressbar][aria-valuenow='30'][aria-label='Banco de dados do ambiente']"
    assert_selector "ol[aria-label='Fases da criação']"
  end

  test "refuses an organization without a status and outside classes" do
    assert_raises(ArgumentError) { ProvisioningStatus.new(organization: nil, origin: ORIGIN, cancel_path: "/cancel", retry_path: "/retry") }
    assert_raises(ArgumentError) { ProvisioningStatus.new(organization: organization(status: "requested"), origin: ORIGIN, cancel_path: "/cancel", retry_path: "/retry", class: "mt-2") }
  end

  test "every preview scenario renders" do
    ProvisioningStatusPreview.public_instance_methods(false).each do |scenario|
      render_preview(scenario)
      assert_selector "section#provisioning-status", count: 1
    end
  end

  private
  def organization(**attributes) = Platform::Organization.new(name: "Acme", slug: "acme", plan: "test", **attributes)

  def render_status(**attributes)
    render_inline(ProvisioningStatus.new(organization: organization(**attributes), origin: ORIGIN, cancel_path: "/cancel", retry_path: "/retry"))
  end
end
