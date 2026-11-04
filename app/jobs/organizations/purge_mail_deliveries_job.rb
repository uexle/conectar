# Retention for one tenant's mail records. A job enqueued inside a tenant is serialized with it and
# performed inside it (activerecord-tenanted), so this only purges the database it already runs in.
# `config/recurring.yml` enqueues one per tenant (`with_each_tenant`); nothing here lists tenants.
class Organizations::PurgeMailDeliveriesJob < ApplicationJob
  def perform
    Organizations::MailDelivery.purge_expired
  end
end
