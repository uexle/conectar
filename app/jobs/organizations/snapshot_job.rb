# Weekly backup of one tenant's database. A job enqueued inside a tenant is performed inside it
# (activerecord-tenanted), so this only copies the database it already runs in.
# `config/recurring.yml` enqueues one per tenant (`with_each_tenant`); nothing here lists tenants.
class Organizations::SnapshotJob < ApplicationJob
  def perform
    Tenancy::Snapshot.take(Tenancy::Record.current_tenant)
  end
end
