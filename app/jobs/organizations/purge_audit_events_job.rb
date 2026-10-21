# Retention for the tenants' audit trails, each inside its own database. The recurring entry (no
# argument) only fans out: one job per tenant, so each purge is queued, retried and reported on its
# own and one tenant that cannot be opened or purged never holds back the others.
class Organizations::PurgeAuditEventsJob < ApplicationJob
  def perform(tenant = nil)
    return Tenancy::Record.tenants.each { |slug| self.class.perform_later(slug) } if tenant.nil?

    Tenancy::Record.with_tenant(tenant) { Organizations::AuditEvent.purge_expired }
  end
end
