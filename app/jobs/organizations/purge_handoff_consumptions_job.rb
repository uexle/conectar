class Organizations::PurgeHandoffConsumptionsJob < ApplicationJob
  def perform
    Organizations::HandoffConsumption.purge_expired
  end
end
