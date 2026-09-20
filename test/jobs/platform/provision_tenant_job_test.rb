require "test_helper"

class Platform::ProvisionTenantJobTest < ActiveJob::TestCase
  test "finishes as success when the request is still active" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )

    Platform::ProvisionTenantJob.perform_now(organization)

    organization.reload
    assert organization.success?
    assert_nil organization.retry_available_at
  end

  test "cancels when the request was marked canceling" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.cancel

    Platform::ProvisionTenantJob.perform_now(organization)

    organization.reload
    assert organization.canceled?
    assert organization.retry_waiting?
  end

  test "does not provision when processing already started" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "processing")

    Platform::ProvisionTenantJob.perform_now(organization)

    assert organization.reload.processing?
  end
end
