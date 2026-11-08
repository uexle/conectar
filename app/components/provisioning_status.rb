# The creation of the portal user's environment, from the request to the ready card (D10): the
# phases while it runs, the wait before a new attempt and, once ready, the EnvironmentCard. It
# holds no live connection: the page around it subscribes to the :provisioning broadcast and is
# refreshed (morphed) when the status or the phase moves. The root stays the same element in every
# state, so provisioning-motion lives through the refreshes: a new request's bar glides up from 0,
# and `finale: true` (the first look at the ready environment after watching it being created)
# holds the checklist, every phase done, for a moment before the card rises in.
class ProvisioningStatus < Ui::Base
  PHASES = Platform::Organization::PROVISIONING_PHASES
  # A fixed value per step, in even steps of 20 up to the ready environment: it names where the job
  # is, it does not measure it. The queue is half a step, since no work has started.
  QUEUED = 10
  PERCENT = { "received" => 20, "database" => 40, "structure" => 60, "project" => 80, "ready" => 100 }.freeze
  CARD = "#{Ui::Card::ROOT} flex flex-col"
  # The finished checklist shows only while provisioning-motion plays the end (closing, then playing);
  # the card waits for it. While closing, the ready phase still looks upcoming.
  FINALE = "hidden group-data-[finale=closing]/finale:flex group-data-[finale=playing]/finale:flex"
  CLOSING_HIDE = "group-data-[finale=closing]/finale:hidden"
  WELCOME = "group-data-[finale=closing]/finale:hidden group-data-[finale=playing]/finale:hidden group-data-[finale=done]/finale:motion-safe:animate-[provisioning-card-in_220ms_var(--ui-ease)_both]"
  BLOCK = "flex flex-col gap-4 p-6"
  TITLE = "text-ui-section font-semibold text-ui-text"
  TEXT = "text-ui-cell text-ui-text-2"
  MARKER = "inline-flex size-5 shrink-0 items-center justify-center rounded-full"
  MARKERS = { done: "#{MARKER} bg-ui-text text-ui-bg", upcoming: "#{MARKER} border border-ui-border-strong" }.freeze
  PHASE_LABELS = { done: "text-ui-body text-ui-text-2", current: "text-ui-body font-medium text-ui-text", upcoming: "text-ui-body text-ui-text-2" }.freeze
  CLOSING_MARKER = MARKERS[:upcoming].sub("inline-flex", "hidden group-data-[finale=closing]/finale:inline-flex")
  ERROR_ICON = { icon: "warning-circle", class: "mt-0.5 size-5 shrink-0 text-ui-danger" }.freeze

  def initialize(organization:, origin:, cancel_path:, retry_path:, finale: false, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a requested organization" unless Platform::Organization::STATUSES.include?(organization&.status)

    @organization = organization
    @origin = origin
    @cancel_path = cancel_path
    @retry_path = retry_path
    @finale = finale
  end

  private

  def state = @organization.status.to_sym

  def name = @organization.name

  # Ready: the checklist is the last frame of creating, so it reads as one.
  def finale? = @finale && state == :success

  def scope = "provisioning_status.#{finale? ? :processing : state}"

  def running? = @organization.requested? || @organization.processing? || finale?

  def phase = finale? ? PHASES.last : @organization.provisioning_phase

  def percent = @organization.requested? ? QUEUED : PERCENT.fetch(phase)

  # The finale closes in two beats: the phase that ran ends at its own percent, then the ready one.
  def closing_percent = PERCENT.fetch(PHASES[-2])

  def last_phase?(key) = key == PHASES.last

  def phase_state(key)
    return :done if finale?

    index = PHASES.index(key)
    current = PHASES.index(phase)
    if index < current then :done
    elsif index == current then :current
    else :upcoming
    end
  end

  def waiting? = @organization.retry_waiting?

  def wait_minutes = [ ((@organization.retry_available_at - Time.current) / 60.0).ceil, 1 ].max

  def wait_attributes
    { data: { controller: "organization-status",
              organization_status_retry_at_value: (@organization.retry_available_at.to_f * 1000).round,
              organization_status_template_value: t("provisioning_status.available_in", minutes: "%{minutes}") } }
  end

  def root
    root_attributes(id: "provisioning-status", class: "group/finale flex flex-col",
                    data: { state:, controller: "provisioning-motion", provisioning_motion_finale_value: finale?, provisioning_motion_closing_value: closing_percent,
                            provisioning_motion_closing_label_value: @organization.provisioning_phase_label(PHASES[-2]),
                            provisioning_motion_intro_value: state == :requested && phase == PHASES.first })
  end
end
