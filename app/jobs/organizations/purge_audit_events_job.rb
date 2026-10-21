# Retention for one tenant's audit trail. A job enqueued inside a tenant is serialized with it and
# performed inside it (activerecord-tenanted), so this only purges the database it already runs in.
# `config/recurring.yml` enqueues one per tenant (`with_each_tenant`); nothing here lists tenants.
class Organizations::PurgeAuditEventsJob < ApplicationJob
  def perform
    Organizations::AuditEvent.purge_expired
  end
end
