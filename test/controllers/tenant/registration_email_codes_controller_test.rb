require "test_helper"

class Tenant::RegistrationEmailCodesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    provision_organization(platform_users(:two), "other")
    host! "acme.conectar.localhost"
    set_authentication(sign_up_enabled: true)
  end

  teardown do
    sign_out
    destroy_tenant "acme", "other"
    Platform::Organization.delete_all
    Platform::EmailCode.delete_all
  end

  test "the right code creates the account in members with its password, signs in and records the sign up" do
    sign_up

    assert_difference [ -> { tenant { Organizations::User.count } }, -> { tenant { Organizations::Session.count } } ], 1 do
      patch tenant_registration_email_code_path, params: { code: delivered_code }
    end

    assert_redirected_to tenant_root_url(host: "acme.conectar.localhost")
    assert cookies[:session_token]
    tenant do
      user = Organizations::User.find_by!(email: "ada@example.com")
      assert user.email_verified?
      assert user.authenticate("secret123")
      assert_equal %w[ members ], user.groups.pluck(:identifier)
      event = Organizations::AuditEvent.find_by!(action: "account.signed_up")
      assert_equal [ user.id, user.id, { "method" => "email_code" } ], [ event.auditable_id, event.actor_id, event.metadata ]
    end
    assert_equal 0, Platform::User.where(email: "ada@example.com").count
    Tenancy::Record.with_tenant("other") { assert_nil Organizations::User.find_by(email: "ada@example.com") }
  end

  test "with the password off the form has none and the account is created without one" do
    set_authentication(password_enabled: false)
    perform_enqueued_jobs { post tenant_signup_path, params: { organizations_user: { first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "ignored1", password_confirmation: "ignored1" } } }
    patch tenant_registration_email_code_path, params: { code: delivered_code }

    assert_redirected_to tenant_root_url(host: "acme.conectar.localhost")
    tenant { assert_not Organizations::User.find_by!(email: "ada@example.com").password_set? }
  end

  test "the password turned off between the code and its use leaves the account without one" do
    sign_up
    set_authentication(password_enabled: false)

    patch tenant_registration_email_code_path, params: { code: delivered_code }

    assert_redirected_to tenant_root_url(host: "acme.conectar.localhost")
    tenant { assert_not Organizations::User.find_by!(email: "ada@example.com").password_set? }
  end

  test "a wrong code creates nothing" do
    sign_up

    assert_no_difference -> { tenant { Organizations::User.count } } do
      patch tenant_registration_email_code_path, params: { code: delivered_code == "000000" ? "000001" : "000000" }
    end
    assert_redirected_to tenant_registration_email_code_path
    assert_nil cookies[:session_token].presence
  end

  test "sign up turned off or closed between the code and its use creates nothing" do
    sign_up
    code = delivered_code
    set_authentication(sign_up_enabled: false)
    patch tenant_registration_email_code_path, params: { code: }
    assert_response :not_found

    set_authentication(sign_up_enabled: true)
    with_mail_unconfigured do
      patch tenant_registration_email_code_path, params: { code: }
      assert_response :not_found
    end
    tenant { assert_nil Organizations::User.find_by(email: "ada@example.com") }
  end

  test "the plan filled between the code and its use creates nothing and says unavailable" do
    sign_up
    tenant do
      (Organizations::User::PLAN_LIMIT - Organizations::User.count).times do |index|
        Organizations::User.create!(first_name: "Fill", last_name: index.to_s, email: "fill#{index}@example.com")
      end
    end

    patch tenant_registration_email_code_path, params: { code: delivered_code }

    assert_redirected_to tenant_signup_path
    follow_redirect!
    assert_select "[role=note]", /Sign up is unavailable at the moment/
    tenant { assert_nil Organizations::User.find_by(email: "ada@example.com") }
  end

  test "the code screen resends to the staged account, sealed, and the new code creates it" do
    with_rate_limit_cache do
      with_fixed_code(111_111) { sign_up }
      travel 61.seconds do
        with_fixed_code(222_222) do
          assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post tenant_registration_email_code_path }
          resent = enqueued_jobs.last[:args]
          assert_kind_of String, resent.last["payload"]
          assert_no_match "Lovelace", resent.to_json
          perform_enqueued_jobs
        end
      end
      assert_redirected_to tenant_registration_email_code_path

      patch tenant_registration_email_code_path, params: { code: "111111" }
      assert_nil cookies[:session_token].presence
      patch tenant_registration_email_code_path, params: { code: "222222" }
      assert_redirected_to tenant_root_url(host: "acme.conectar.localhost")
      tenant { assert Organizations::User.find_by!(email: "ada@example.com").authenticate("secret123") }
    end
  end

  test "resend without a staged account queues a job without payload, which sends nothing" do
    sign_up
    tenant { Organizations::EmailCode.delete_all }

    assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post tenant_registration_email_code_path }
    assert_nil enqueued_jobs.last[:args].last["payload"]
    assert_no_difference [ -> { tenant { Organizations::EmailCode.count } }, -> { ActionMailer::Base.deliveries.size } ] do
      perform_enqueued_jobs
    end

    assert_redirected_to tenant_registration_email_code_path
  end

  test "an expired code creates nothing" do
    sign_up
    code = delivered_code

    travel Authentication::OneTimeCode::TTL + 1.minute do
      assert_no_difference -> { tenant { Organizations::User.count } } do
        patch tenant_registration_email_code_path, params: { code: }
      end
    end
  end

  private
  def tenant(&) = Tenancy::Record.with_tenant("acme", &)

  def set_authentication(**values)
    tenant { assert Organizations::Setting[:authentication].update(**values) }
  end

  def sign_up
    params = { first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "secret123", password_confirmation: "secret123" }
    perform_enqueued_jobs { post tenant_signup_path, params: { organizations_user: params } }
    assert_redirected_to tenant_registration_email_code_path
    follow_redirect!
    assert_select "form[action=?]", tenant_registration_email_code_path
  end
end
