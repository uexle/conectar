require "test_helper"
require "turbo/broadcastable/test_helper"

class Platform::ReleaseRetryJobTest < ActiveJob::TestCase
  include Turbo::Broadcastable::TestHelper

  setup do
    @organization = Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
    @organization.update!(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    @stream = [ @organization, :provisioning ]
  end

  test "refreshes the organization's stream once the retry is allowed" do
    travel Platform::Organization::RETRY_AFTER + 1.second

    assert_equal [ "refresh" ], released.map { |broadcast| broadcast["action"] }
  end

  test "does not refresh while the wait goes on, or once the organization was requested again" do
    assert_empty released

    travel Platform::Organization::RETRY_AFTER + 1.second
    Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
    assert @organization.reload.requested?

    assert_empty released
  end

  private
  def released
    capture_turbo_stream_broadcasts(@stream) do
      perform_enqueued_jobs(only: Turbo::Streams::BroadcastStreamJob) { Platform::ReleaseRetryJob.perform_now(@organization) }
    end
  end
end
