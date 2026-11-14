require "test_helper"

class Organizations::SettingTest < ActiveSupport::TestCase
  include MailTestHelper

  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "setorg")
    provision_organization(platform_users(:two), "othorg")
  end

  teardown do
    destroy_tenant "setorg", "othorg"
    Platform::Organization.where(slug: %w[ setorg othorg ]).delete_all
  end

  test "a new tenant has no rows and both schemes on" do
    Tenancy::Record.with_tenant("setorg") do
      assert_empty Organizations::Setting.all
      assert Organizations::Setting[:access].jwt_enabled
      assert Organizations::Setting[:access].basic_enabled
    end
  end

  test "Google sign-in is off without a row, for new and existing tenants alike" do
    Tenancy::Record.with_tenant("setorg") do
      assert_not Organizations::Setting[:authentication].google_enabled
      assert Organizations::Setting[:access].update(jwt_enabled: false)
      assert_not Organizations::Setting[:authentication].google_enabled
    end
  end

  test "Google sign-in turns on only with credentials, and on or off is audited by key" do
    Tenancy::Record.with_tenant("setorg") do
      section = Organizations::Setting[:authentication]
      assert_not section.update(google_enabled: true)
      assert section.errors.added?(:google_enabled, :unavailable)

      ENV["GOOGLE_CLIENT_ID"] = "id"
      ENV["GOOGLE_CLIENT_SECRET"] = "secret"
      Organizations::AuditEvent.delete_all
      assert Organizations::Setting[:authentication].update(google_enabled: true)
      assert Organizations::Setting[:authentication].google_enabled
      assert Organizations::Setting[:authentication].update(google_enabled: false)

      assert_equal [ [ "setting.created", "Google" ], [ "setting.updated", "Google" ] ],
        Organizations::AuditEvent.order(:id).pluck(:action, :auditable_label)
    end
  ensure
    ENV.delete("GOOGLE_CLIENT_ID")
    ENV.delete("GOOGLE_CLIENT_SECRET")
  end

  test "without a row the sign-in reads password and code on, Google and sign up off" do
    Tenancy::Record.with_tenant("setorg") do
      section = Organizations::Setting[:authentication]

      assert_equal [ true, true, false, false ], section.attributes.values_at("password_enabled", "email_code_enabled", "google_enabled", "sign_up_enabled")
      assert_empty Organizations::Setting.all
    end
  end

  test "refuses turning every sign-in method off, and saves nothing" do
    Tenancy::Record.with_tenant("setorg") do
      section = Organizations::Setting[:authentication]

      assert_not section.update(password_enabled: false, email_code_enabled: false)
      assert section.errors.added?(:base, :all_disabled)
      assert_empty Organizations::Setting.all
    end
  end

  test "refuses leaving an owner without a method they can use, method by method" do
    Tenancy::Record.with_tenant("setorg") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)

      # Only the password: the owner has one.
      assert Organizations::Setting[:authentication].update(email_code_enabled: false)
      reset_settings

      # Only the password, for an owner without one.
      owner.update_column(:password_digest, nil)
      assert_owner_locked_out(email_code_enabled: false)

      # Only the code, without mail in the installation.
      with_mail_unconfigured { assert_owner_locked_out(password_enabled: false) }
      assert Organizations::Setting[:authentication].update(password_enabled: false)
      reset_settings

      # Only Google: credentials and a link are both needed.
      with_google do
        assert_owner_locked_out(password_enabled: false, email_code_enabled: false, google_enabled: true)
        owner.identities.create!(provider: "google_oauth2", uid: "sub-1")
        assert Organizations::Setting[:authentication].update(password_enabled: false, email_code_enabled: false, google_enabled: true)
      end
    end
  end

  test "Google kept on while the credentials are gone stays saved when the rest of the section changes" do
    Tenancy::Record.with_tenant("setorg") do
      with_google { assert Organizations::Setting[:authentication].update(google_enabled: true) }

      assert Organizations::Setting[:authentication].update(sign_up_enabled: true)
      assert Organizations::Setting[:authentication].google_enabled
      assert_not Organizations::Setting[:authentication].update(google_enabled: false, password_enabled: false, email_code_enabled: false)
    end
  end

  test "the sign-up ways follow the switch, the methods, mail and Google" do
    Tenancy::Record.with_tenant("setorg") do
      section = Organizations::Setting[:authentication]
      assert_not section.email_sign_up?
      assert_not section.google_sign_up?

      section.sign_up_enabled = true
      assert section.email_sign_up?
      section.password_enabled = false
      assert section.email_sign_up?
      section.email_code_enabled = false
      assert_not section.email_sign_up?
      section.password_enabled = true
      with_mail_unconfigured { assert_not section.email_sign_up? }

      section.google_enabled = true
      assert_not section.google_sign_up?
      with_google { assert section.google_sign_up? }
      section.sign_up_enabled = false
      with_google { assert_not section.google_sign_up? }
    end
  end

  test "each changed sign-in key is its own audit event and an unchanged one records nothing" do
    Tenancy::Record.with_tenant("setorg") do
      Organizations::AuditEvent.delete_all

      assert Organizations::Setting[:authentication].update(password_enabled: true, email_code_enabled: false, sign_up_enabled: true)
      assert Organizations::Setting[:authentication].update(password_enabled: true, email_code_enabled: false, sign_up_enabled: true)

      assert_equal [
        [ "setting.created", "Email code", { "value" => [ true, false ] } ],
        [ "setting.created", "Sign up", { "value" => [ false, true ] } ]
      ], Organizations::AuditEvent.order(:id).pluck(:action, :auditable_label, :diff)
    end
  end

  test "refuses turning both schemes off" do
    Tenancy::Record.with_tenant("setorg") do
      access = Organizations::Setting[:access]

      assert_not access.update(jwt_enabled: false, basic_enabled: false)
      assert access.errors.added?(:base, :all_disabled)
      assert_equal [ "Keep at least one authentication method." ], access.errors.full_messages
      assert_empty Organizations::Setting.all
    end
  end

  test "each changed scheme is its own audit event, labelled by the parameter" do
    Tenancy::Record.with_tenant("setorg") do
      Organizations::AuditEvent.delete_all

      assert Organizations::Setting[:access].update(jwt_enabled: false)
      assert Organizations::Setting[:access].update(jwt_enabled: true, basic_enabled: false)

      events = Organizations::AuditEvent.order(:id).pluck(:action, :auditable_label, :diff)
      assert_equal [
        [ "setting.created", "JWT", { "value" => [ true, false ] } ],
        [ "setting.updated", "JWT", { "value" => [ false, true ] } ],
        [ "setting.created", "HTTP Basic", { "value" => [ true, false ] } ]
      ], events
    end
  end

  test "what one tenant loaded is not read in another" do
    Tenancy::Record.with_tenant("setorg") do
      assert Organizations::Setting[:access].update(jwt_enabled: false)
      assert_not Organizations::Setting[:access].jwt_enabled
    end

    Tenancy::Record.with_tenant("othorg") { assert Organizations::Setting[:access].jwt_enabled }
    Tenancy::Record.with_tenant("setorg") { assert_not Organizations::Setting[:access].jwt_enabled }
  end

  private
  def reset_settings
    Organizations::Setting.delete_all
    Organizations::Setting.forget_loaded_values
  end

  def assert_owner_locked_out(**values)
    section = Organizations::Setting[:authentication]
    assert_not section.update(**values)
    assert section.errors.added?(:base, :owner_locked_out)
    assert_empty Organizations::Setting.all
  end

  def with_google
    ENV["GOOGLE_CLIENT_ID"] = "id"
    ENV["GOOGLE_CLIENT_SECRET"] = "secret"
    yield
  ensure
    ENV.delete("GOOGLE_CLIENT_ID")
    ENV.delete("GOOGLE_CLIENT_SECRET")
  end
end
