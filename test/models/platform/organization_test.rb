require "test_helper"

class Platform::OrganizationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "register creates a requested organization and enqueues provision" do
    organization = nil

    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      organization = Platform::Organization.register(
        platform_user: platform_users(:one),
        name: "Acme",
        slug: "acme"
      )
    end

    assert organization.persisted?
    assert organization.requested?
    assert_equal "test", organization.plan
    assert_equal platform_users(:one), organization.created_by
  end

  test "normalizes slug and name" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: " Acme ",
      slug: " ACME "
    )

    assert_equal "acme", organization.slug
    assert_equal "Acme", organization.name
  end

  test "rejects a reserved slug" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Admin",
      slug: "admin"
    )

    assert_not organization.persisted?
    assert organization.errors.of_kind?(:slug, :reserved)
  end

  test "rejects a short or invalid slug" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "ac"
    )

    assert_not organization.persisted?
    assert organization.errors.of_kind?(:slug, :invalid)
  end

  test "rejects a duplicate slug" do
    Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization = Platform::Organization.register(
      platform_user: platform_users(:two),
      name: "Acme Two",
      slug: "acme"
    )

    assert_not organization.persisted?
    assert organization.errors.of_kind?(:slug, :taken)
  end

  test "rejects a second organization for the same platform user" do
    first = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Beta",
      slug: "beta"
    )

    assert_equal first, organization
    assert_equal "acme", organization.slug
    assert_equal 1, Platform::Organization.where(created_by: platform_users(:one)).count
  end

  test "cancel marks a requested organization as canceling without enqueueing" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )

    assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
      assert organization.cancel
    end

    assert organization.canceling?
  end

  test "cannot cancel after processing starts" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "processing")

    assert_not organization.cancel
    assert organization.processing?
  end

  test "retry is allowed one hour after cancel or error" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "canceled", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)

    assert_not organization.retry_allowed?
    travel Platform::Organization::RETRY_AFTER + 1.second

    assert organization.retry_allowed?
    assert_equal "unrequested", organization.display_status
    assert_equal "canceled", organization.progress_status
  end

  test "retry requeues provision on the same organization" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    travel Platform::Organization::RETRY_AFTER + 1.second

    retried = nil
    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      retried = Platform::Organization.register(
        platform_user: platform_users(:one),
        name: "Acme West",
        slug: "acmewest"
      )
    end

    assert_equal organization, retried
    assert retried.requested?
    assert_equal "acmewest", retried.slug
    assert_nil retried.retry_available_at
  end

  test "retry does not reset a standard plan" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(plan: "standard", status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    travel Platform::Organization::RETRY_AFTER + 1.second

    retried = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme West",
      slug: "acmewest"
    )

    assert_equal organization, retried
    assert_equal "standard", retried.plan
  end

  test "rejects the retired free plan value" do
    organization = Platform::Organization.new(
      name: "Acme",
      slug: "acme",
      created_by: platform_users(:one),
      plan: "free",
      status: "requested"
    )

    assert_not organization.valid?
    assert organization.errors.of_kind?(:plan, :inclusion)
  end

  test "limited_for? is true without a row and false on standard" do
    assert Platform::Organization.limited_for?(nil)
    assert Platform::Organization.limited_for?("missing")

    Platform::Organization.create!(
      name: "Acme",
      slug: "acme",
      created_by: platform_users(:one),
      plan: "standard",
      status: "success"
    )

    assert_not Platform::Organization.limited_for?("acme")
    assert Platform::Organization.limited_for?("other")
  end

  test "retry keeps the previous organization when the slug is reserved" do
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    travel Platform::Organization::RETRY_AFTER + 1.second

    retried = nil
    assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
      retried = Platform::Organization.register(
        platform_user: platform_users(:one),
        name: "Admin",
        slug: "admin"
      )
    end

    assert_equal organization, retried
    assert retried.errored?
    assert retried.errors.of_kind?(:slug, :reserved)
    assert_equal "acme", retried.reload.slug
  end
end
