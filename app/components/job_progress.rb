# Where a background job stands, as one line: a turning ring while it runs, then done or failed with
# the reason. Frameless, so it sits in whatever holds it (the builder's pending changes today). The
# texts come from the caller; the page around it refreshes when the job moves.
class JobProgress < Ui::Base
  STATES = {
    running: { role: "status", color: "text-ui-accent" },
    succeeded: { role: "status", icon: "check-circle", color: "text-ui-success" },
    failed: { role: "alert", icon: "warning-circle", color: "text-ui-danger" }
  }.freeze

  def initialize(state:, title:, detail: nil, **html)
    super(**html)
    @state = choice!(:state, state, STATES.keys)
    @title = title
    @detail = detail.presence
  end

  private

  def look = STATES.fetch(@state)

  def running? = @state == :running

  def root
    root_attributes(role: look.fetch(:role), aria: { live: (running? || @state == :succeeded ? "polite" : nil), busy: (running? || nil) }.compact,
                    data: { state: @state }, class: "flex items-start gap-2.5")
  end
end
