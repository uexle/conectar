require "test_helper"

class LogContext::JobTest < ActiveJob::TestCase
  self.use_transactional_tests = false

  class ProbeJob < ApplicationJob
    cattr_accessor :seen

    def perform
      self.class.seen = { request_id: Current.request_id, tenant: Tenancy::Record.current_tenant }
      ActiveJob::Base.logger.info("probe running")
    end
  end

  setup do
    @io = StringIO.new
    @previous = ActiveJob::Base.logger
    ActiveJob::Base.logger = ActiveSupport::TaggedLogging.logger(@io)
  end

  teardown do
    ActiveJob::Base.logger = @previous
    destroy_tenant "logorg"
    Platform::Organization.delete_all
  end

  test "carries the request id from the enqueuing request into the job" do
    Current.request_id = "req-123"
    ProbeJob.perform_later
    Current.reset
    perform_enqueued_jobs

    assert_equal "req-123", ProbeJob.seen[:request_id]
    assert_match(/\[request_id=req-123\] probe running/, @io.string)
  end

  test "tags the job lines with the tenant it runs in" do
    provision_organization(platform_users(:one), "logorg")

    Tenancy::Record.with_tenant("logorg") { ProbeJob.perform_later }
    perform_enqueued_jobs

    assert_equal "logorg", ProbeJob.seen[:tenant]
    assert_match(/\[tenant=logorg\] probe running/, @io.string)
  end

  test "a job enqueued outside a request has no request id" do
    ProbeJob.perform_later
    perform_enqueued_jobs

    assert_nil ProbeJob.seen[:request_id]
    assert_no_match(/request_id=/, @io.string[/.*probe running/])
  end
end
