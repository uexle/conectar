require "test_helper"

class Organizations::PurgeHandoffConsumptionsJobTest < ActiveJob::TestCase
  setup do
    %w[ handoffpurgea handoffpurgeb ].each do |slug|
      Tenancy::Record.create_tenant(slug)
      Tenancy::Record.with_tenant(slug) do
        Organizations::HandoffConsumption.create!(jti: "expired", expires_at: 1.second.ago)
        Organizations::HandoffConsumption.create!(jti: "fresh", expires_at: 30.seconds.from_now)
      end
    end
  end

  teardown { destroy_tenant "handoffpurgea", "handoffpurgeb" }

  test "purges expired claims only inside the job's tenant" do
    Tenancy::Record.with_tenant("handoffpurgea") { Organizations::PurgeHandoffConsumptionsJob.perform_now }

    assert_equal [ "fresh" ], Tenancy::Record.with_tenant("handoffpurgea") { Organizations::HandoffConsumption.pluck(:jti) }
    assert_equal 2, Tenancy::Record.with_tenant("handoffpurgeb") { Organizations::HandoffConsumption.count }
  end

  test "production enqueues one job in each tenant" do
    recurring = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)
    assert_equal "Tenancy::Record.with_each_tenant { Organizations::PurgeHandoffConsumptionsJob.perform_later }",
      recurring.dig("production", "purge_organizations_handoff_consumptions", "command")
  end
end
