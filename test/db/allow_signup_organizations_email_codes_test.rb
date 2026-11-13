require "test_helper"
require Rails.root.join("db/tenants_migrate/20261113120000_allow_signup_organizations_email_codes")

class AllowSignupOrganizationsEmailCodesTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup { provision_organization(platform_users(:one), "migorg") }
  teardown { destroy_tenant "migorg"; Platform::Organization.where(slug: "migorg").delete_all }

  test "a sign up code row needs no user and is found by email and purpose; rolling back requires the user again" do
    Tenancy::Record.with_tenant("migorg") do
      run_tenant_migration(AllowSignupOrganizationsEmailCodes, :down)
      assert_not column_null?
      assert_not connection.index_exists?(:organizations_email_codes, %i[ email purpose ])

      run_tenant_migration(AllowSignupOrganizationsEmailCodes, :up)
      assert column_null?
      assert connection.index_exists?(:organizations_email_codes, %i[ email purpose ])
      Organizations::EmailCode.reset_column_information
      assert Organizations::EmailCode.issue(purpose: :sign_up, email: "new@example.com")
    end
  end

  private
  def connection = Tenancy::Record.lease_connection

  def column_null?
    connection.columns(:organizations_email_codes).find { it.name == "user_id" }.null
  end
end
