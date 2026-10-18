# Retention for the mail delivery records: the control plane directly, then each
# tenant inside its own database. One broken tenant does not stop the others.
class PurgeMailDeliveriesJob < ApplicationJob
  def perform
    Platform::MailDelivery.purge_expired

    Tenancy::Record.with_each_tenant do |tenant|
      Organizations::MailDelivery.purge_expired
    rescue StandardError => error
      Rails.error.report(error, handled: true, context: { tenant: })
    end
  end
end
