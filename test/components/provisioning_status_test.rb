require "test_helper"

class ProvisioningStatusTest < ViewComponent::TestCase
  ORIGIN = "http://acme.conectar.localhost".freeze

  test "requested is the queue at the first phase, with cancel" do
    render_status(status: "requested")

    assert_selector "section#provisioning-status[data-state=requested] h2", text: "Request for Acme"
    # Nothing runs yet: the bar is empty, and the job taking the request is the first move.
    assert_selector "progress[value='0'][aria-label='Request sent']"
    assert_selector "[data-progress-part=value]", text: "0%"
    assert_selector "li[data-phase=queued][aria-current=step]", text: "Request sent"
    assert_selector "li[data-phase=received][data-phase-state=upcoming]", text: "Request received"
    assert_selector "form[action='/cancel'][method=post] button[type=submit]", text: "Cancel request"
    assert_text "You can cancel only before creation starts."
  end

  test "processing marks the phases done, current and upcoming, with a growing percent" do
    percents = %w[ received database structure project ready ].map do |phase|
      render_status(status: "processing", provisioning_phase: phase)
      page.find("progress")["value"].to_i
    end

    assert_equal [ 10, 40, 60, 80, 100 ], percents
    assert_equal ProvisioningStatus::PERCENT.keys, Platform::Organization::PROVISIONING_PHASES
    # The job taking the request checks the queue off and moves the bar.
    assert_operator ProvisioningStatus::PERCENT.fetch("queued"), :<, percents.first

    render_status(status: "processing", provisioning_phase: "structure")
    assert_equal %w[ done done done current upcoming upcoming ], page.all("li[data-phase]").map { |li| li["data-phase-state"] }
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
    assert_no_selector "progress, ol, form, a, button"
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

  test "success is the welcome card of the environment" do
    render_status(status: "success")

    assert_selector "section#provisioning-status[data-state=success][data-provisioning-motion-finale-value=false] > div > #environment-card[data-variant=welcome]"
    assert_no_selector "progress, form[action='/cancel'], li[data-phase]"
  end

  test "the finale puts the checklist with every phase done before the welcome card" do
    render_status(status: "success", finale: true)

    root = "section#provisioning-status[data-state=success][data-provisioning-motion-finale-value=true]"
    assert_selector "#{root}[data-provisioning-motion-closing-value='80'][data-provisioning-motion-closing-label-value='First project, Owners and Members'] > div.hidden + div > #environment-card[data-variant=welcome]"
    assert_selector "#provisioning-progress [data-progress-part=label]", text: "Ready to sign in"
    assert_selector "#provisioning-progress [data-progress-part=value]", text: "100%"
    assert_selector "#{root} > div.group-data-\\[finale\\=closing\\]\\/finale\\:flex.group-data-\\[finale\\=playing\\]\\/finale\\:flex"
    # While closing, the ready phase still looks upcoming; its check comes on the next beat.
    assert_selector "li[data-phase=ready] span.group-data-\\[finale\\=closing\\]\\/finale\\:hidden svg"
    assert_selector "li[data-phase=ready] span.hidden.group-data-\\[finale\\=closing\\]\\/finale\\:inline-flex.border"
    assert_no_selector "li[data-phase=project] span.hidden"
    assert_equal %w[ done ] * 6, page.all("li[data-phase]").map { |li| li["data-phase-state"] }
    assert_selector "#provisioning-progress progress[value='100']"
    assert_no_selector "[aria-current=step], form[action='/cancel']"
    assert_selector "#environment-card[data-variant=welcome] h2", text: "Acme"
    assert_selector "input[readonly][value='#{ORIGIN}'][aria-label=Address]"
    assert_selector "form[action='/handoff/start/acme'][method=post][target=_blank][rel~=noopener] button#provisioning-open", text: "Open environment"
  end

  test "on the ready card, Open sits on the line of the name and the address has its own line below" do
    render_status(status: "success")

    assert_selector "#environment-card div:has(> span[aria-hidden=true] + div > h2) button#provisioning-open"
    assert_selector "#environment-card input[aria-label=Address]"
    assert_no_selector "#environment-card div:has(input[aria-label=Address]):not(:has(h2)) button#provisioning-open"
  end

  test "speaks pt-BR" do
    I18n.with_locale(:"pt-BR") { render_status(status: "processing", provisioning_phase: "database") }

    assert_text "Criando Acme"
    assert_selector "progress[value='40'][aria-label='Banco de dados do ambiente']"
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

  def render_status(finale: false, **attributes)
    render_inline(ProvisioningStatus.new(organization: organization(**attributes), origin: ORIGIN, cancel_path: "/cancel", retry_path: "/retry", finale:))
  end
end
