require "test_helper"

class Platform::ProvisionTenantJobTest < ActiveJob::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "acme", "alphaorg", "betaorg"
    Platform::Organization.delete_all
  end

  test "creates the tenant sqlite, seeds access, and clones the digest" do
    organization = register(platform_users(:one), "acme")

    Platform::ProvisionTenantJob.perform_now(organization)

    organization.reload
    assert organization.success?
    assert_nil organization.retry_available_at
    assert Tenancy::Record.tenant_exist?("acme")
    assert_equal "test-tenant", Tenancy::Record.current_tenant

    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      assert_equal platform_users(:one).password_digest, owner.password_digest
      assert owner.authenticate("password")
      assert_equal [ "owners" ], owner.groups.map(&:identifier)
      assert owner.allow?(:schema, :manage, project: "shop", scope: :all)
      assert owner.allow?(:api, :read)
      project = Organizations::Project.sole
      assert_equal "Acme", project.name
      assert_match(/\A[a-z0-9]{12}\z/, project.identifier)
    end
  end

  test "clones a verified email and a missing password to the owner" do
    verified_at = Time.zone.parse("2026-10-18 09:00:00")
    platform_user = Platform::User.create!(first_name: "Nop", last_name: "Ass", email: "nopass@example.com", email_verified_at: verified_at)
    organization = register(platform_user, "alphaorg")

    Platform::ProvisionTenantJob.perform_now(organization)

    assert organization.reload.success?
    Tenancy::Record.with_tenant("alphaorg") do
      owner = Organizations::User.find_by!(email: "nopass@example.com")
      assert_nil owner.password_digest
      assert_equal verified_at, owner.email_verified_at
    end
  end

  test "cancels when the request was marked canceling" do
    organization = register(platform_users(:one), "acme")
    organization.cancel

    Platform::ProvisionTenantJob.perform_now(organization)

    organization.reload
    assert organization.canceled?
    assert organization.retry_waiting?
    assert_not Tenancy::Record.tenant_exist?("acme")
  end

  test "does not provision when processing already started" do
    organization = register(platform_users(:one), "acme")
    organization.update!(status: "processing")

    Platform::ProvisionTenantJob.perform_now(organization)

    assert organization.reload.processing?
    assert_not Tenancy::Record.tenant_exist?("acme")
  end

  test "marks error and drops a half-built tenant when seed fails" do
    organization = register(platform_users(:one), "acme")
    job = Class.new(Platform::ProvisionTenantJob) do
      def provision(*)
        raise "provision failed"
      end
    end

    job.perform_now(organization)

    organization.reload
    assert organization.errored?
    assert organization.retry_waiting?
    assert_not Tenancy::Record.tenant_exist?("acme")
  end

  test "retry replaces a leftover sqlite and succeeds" do
    Tenancy::Record.create_tenant("acme")
    organization = register(platform_users(:one), "acme")
    organization.update!(status: "error", retry_available_at: 1.hour.ago)

    retried = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    Platform::ProvisionTenantJob.perform_now(retried)

    assert retried.reload.success?
    Tenancy::Record.with_tenant("acme") do
      assert Organizations::User.exists?(email: platform_users(:one).email)
    end
  end

  test "does not leak users between tenant sqlite files" do
    Platform::ProvisionTenantJob.perform_now(register(platform_users(:one), "alphaorg"))
    Platform::ProvisionTenantJob.perform_now(register(platform_users(:two), "betaorg"))

    Tenancy::Record.with_tenant("alphaorg") do
      assert_equal [ "one@example.com" ], Organizations::User.pluck(:email)
    end
    Tenancy::Record.with_tenant("betaorg") do
      assert_equal [ "two@example.com" ], Organizations::User.pluck(:email)
    end
  end

  private
  def register(platform_user, slug)
    Platform::Organization.register(platform_user:, name: "Acme", slug:)
  end
end
