# Retention for the control-plane mail records. Tenants have their own job, so
# a failure here does not stop their sweep.
class Platform::PurgeMailDeliveriesJob < ApplicationJob
  def perform
    Platform::MailDelivery.purge_expired
  end
end
