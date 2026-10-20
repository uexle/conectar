# Retention for the tenants' mail records, each inside its own database. One
# tenant that cannot be opened or purged does not stop the others.
class Organizations::PurgeMailDeliveriesJob < ApplicationJob
  def perform
    Tenancy::Record.tenants.each do |tenant|
      Tenancy::Record.with_tenant(tenant) { Organizations::MailDelivery.purge_expired }
    rescue StandardError => error
      Rails.error.report(error, handled: true, context: { tenant: })
    end
  end
end
