# Retention for the control-plane audit trail (the only way events leave it). Tenants have their
# own job, so a failure here does not stop their sweep.
class Platform::PurgeAuditEventsJob < ApplicationJob
  def perform
    Platform::AuditEvent.purge_expired
  end
end
