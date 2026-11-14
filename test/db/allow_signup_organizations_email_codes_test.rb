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

  test "going up keeps the pending codes of sign in, reauthenticate and verify email, still redeemable once" do
    Tenancy::Record.with_tenant("migorg") do
      run_tenant_migration(AllowSignupOrganizationsEmailCodes, :down)
      user = Organizations::User.first
      codes = %i[ sign_in reauthenticate verify_email ].index_with { |purpose| Organizations::EmailCode.issue(user, purpose:) }
      before = connection.select_rows("SELECT id, user_id, purpose, email, code_digest FROM organizations_email_codes ORDER BY id")
      assert_equal 3, before.size

      run_tenant_migration(AllowSignupOrganizationsEmailCodes, :up)
      Organizations::EmailCode.reset_column_information

      assert_equal before, connection.select_rows("SELECT id, user_id, purpose, email, code_digest FROM organizations_email_codes ORDER BY id")
      codes.each do |purpose, code|
        assert Organizations::EmailCode.verify(user, purpose:, code:), "#{purpose} should be accepted"
        assert_equal false, Organizations::EmailCode.verify(user, purpose:, code:), "#{purpose} is single use"
      end
    end
  end

  test "going down keeps the rows that have a user and brings NOT NULL back" do
    Tenancy::Record.with_tenant("migorg") do
      user = Organizations::User.first
      %i[ sign_in verify_email ].each { |purpose| Organizations::EmailCode.issue(user, purpose:) }
      before = connection.select_rows("SELECT id, purpose FROM organizations_email_codes ORDER BY id")
      assert_equal 2, before.size

      run_tenant_migration(AllowSignupOrganizationsEmailCodes, :down)

      assert_equal before, connection.select_rows("SELECT id, purpose FROM organizations_email_codes ORDER BY id")
      assert_not column_null?
      run_tenant_migration(AllowSignupOrganizationsEmailCodes, :up)
    end
  end

  test "going down fails and loses nothing while a pending sign up code (no user) exists: the rollback is not lossless" do
    Tenancy::Record.with_tenant("migorg") do
      Organizations::EmailCode.issue(purpose: :sign_up, email: "new@example.com")
      Organizations::EmailCode.issue(Organizations::User.first, purpose: :sign_in)
      before = connection.select_rows("SELECT id, user_id, purpose FROM organizations_email_codes ORDER BY id")

      assert_raises(ActiveRecord::ActiveRecordError) { run_tenant_migration(AllowSignupOrganizationsEmailCodes, :down) }

      assert column_null?
      assert_equal before, connection.select_rows("SELECT id, user_id, purpose FROM organizations_email_codes ORDER BY id")
    end
  end

  private
  def connection = Tenancy::Record.lease_connection

  def column_null?
    connection.columns(:organizations_email_codes).find { it.name == "user_id" }.null
  end
end
