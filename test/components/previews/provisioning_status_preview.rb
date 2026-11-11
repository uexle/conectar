# The creation card of the portal wizard, one scenario per state of the organization (D10).
class ProvisioningStatusPreview < ViewComponent::Preview
  # Requested: the queue, with Cancel request.
  def requested = status(status: "requested")

  # Processing, one scenario per phase of the job.
  def processing_received = status(status: "processing")
  def processing_database = status(status: "processing", provisioning_phase: "database")
  def processing_structure = status(status: "processing", provisioning_phase: "structure")
  def processing_project = status(status: "processing", provisioning_phase: "project")
  def processing_ready = status(status: "processing", provisioning_phase: "ready")

  # Canceling: creation will not start.
  def canceling = status(status: "canceling")

  # Canceled and failed while the new attempt waits (42 min left).
  def canceled = status(status: "canceled", retry_available_at: 42.minutes.from_now)
  def error = status(status: "error", provisioning_phase: "structure", retry_available_at: 42.minutes.from_now)

  # Released: the button leads back to the environment step.
  def canceled_released = status(status: "canceled")
  def error_released = status(status: "error", provisioning_phase: "structure")

  # Ready: the address, Open and the next steps.
  def success = status(status: "success")

  # Ready, first look after watching: the finished checklist (shown only while the motion plays) and the card.
  def success_finale = status(finale: true, status: "success")

  private

  def status(finale: false, **attributes)
    organization = Platform::Organization.new(name: "Loja Aurora", slug: "lojaaurora", plan: "test", **attributes)
    render ProvisioningStatus.new(organization:, origin: "https://lojaaurora.conectar.app", cancel_path: "#cancel", retry_path: "#retry", finale:)
  end
end
