require "test_helper"

class ApplicationJobTest < ActiveJob::TestCase
  class AuditingJob < ApplicationJob
    def perform
      Audit::Recorder.record(trail: Platform::AuditEvent, action: "organization.status_changed")
    end
  end

  teardown { Current.reset }

  test "what a job writes is audited as the job, not as the request that enqueued it" do
    Current.session = platform_users(:staff).sessions.create!
    Current.source = "web"

    AuditingJob.perform_now

    event = Platform::AuditEvent.order(:id).last
    assert_equal "job", event.source
    assert_equal "system", event.actor_label
    assert_nil event.actor_id
    assert_equal "web", Current.source, "the request context is back after the job"
    assert_equal platform_users(:staff), Current.platform_user
  end
end
