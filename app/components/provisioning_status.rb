# The creation of the portal user's environment, from the request to the ready card (D10): the
# phases while it runs, the wait before a new attempt and, once ready, the address with Open. It
# holds no live connection: the page around it subscribes to the :provisioning broadcast and is
# refreshed when the status or the phase moves.
class ProvisioningStatus < Ui::Base
  PHASES = Platform::Organization::PROVISIONING_PHASES
  # A fixed value per phase, growing: it names where the job is, it does not measure it.
  PERCENT = { "received" => 10, "database" => 30, "structure" => 55, "project" => 80, "ready" => 95 }.freeze
  CARD = "#{Ui::Card::ROOT} flex flex-col"
  BLOCK = "flex flex-col gap-4 p-6"
  TITLE = "text-ui-section font-semibold text-ui-text"
  TEXT = "text-ui-cell text-ui-text-2"
  KICKER = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
  MARKER = "inline-flex size-5 shrink-0 items-center justify-center rounded-full"
  MARKERS = { done: "#{MARKER} bg-ui-text text-ui-bg", upcoming: "#{MARKER} border border-ui-border-strong" }.freeze
  PHASE_LABELS = { done: "text-ui-body text-ui-text-2", current: "text-ui-body font-medium text-ui-text", upcoming: "text-ui-body text-ui-text-2" }.freeze
  OUTCOME_ICONS = {
    error: { icon: "warning-circle", class: "mt-0.5 size-5 shrink-0 text-ui-danger" },
    success: { icon: "check", class: "inline-flex size-8 shrink-0 items-center justify-center rounded-full bg-ui-success text-ui-bg" }
  }.freeze

  def initialize(organization:, origin:, cancel_path:, retry_path:, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a requested organization" unless Platform::Organization::STATUSES.include?(organization&.status)

    @organization = organization
    @origin = origin
    @cancel_path = cancel_path
    @retry_path = retry_path
  end

  private

  def state = @organization.status.to_sym

  def name = @organization.name

  def scope = "provisioning_status.#{state}"

  def running? = @organization.requested? || @organization.processing?

  def phase = @organization.provisioning_phase

  def percent = PERCENT.fetch(phase)

  def phase_state(key)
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

  def root = root_attributes(id: "provisioning-status", data: { state: state }, class: CARD)
end
