require "test_helper"

class Tenant::RegistrationsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper, GoogleTestHelper

  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! "acme.conectar.localhost"
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "sign up is off by default: no link, and none of its routes exist" do
    get tenant_login_path
    assert_select "a[href=?]", tenant_signup_path, false

    get tenant_signup_path
    assert_response :not_found
    assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post tenant_signup_path, params: { organizations_user: signup_params } }
    assert_response :not_found
    get tenant_registration_email_code_path
    assert_response :not_found
    post tenant_registration_email_code_path
    assert_response :not_found
    patch tenant_registration_email_code_path, params: { code: "123456" }
    assert_response :not_found
    configure_google
    set_authentication(google_enabled: true)
    post tenant_google_sign_up_path
    assert_response :not_found
    get consume_tenant_google_sign_up_path(token: "x")
    assert_response :not_found
  end

  test "the form asks for the password only while it is on, and offers Google only while that way is open" do
    set_authentication(sign_up_enabled: true)
    get tenant_signup_path

    assert_response :success
    assert_select "title", text: "Create account · conectar"
    assert_select "section header p.font-ui-mono", "acme.conectar.localhost"
    assert_select "p", text: "Your account belongs to this environment and joins the members group."
    assert_select "form[action=?]", tenant_signup_path do
      assert_select "input[name=?]", "organizations_user[first_name]"
      assert_select "input[name=?]", "organizations_user[last_name]"
      assert_select "input[name=?][type=email]", "organizations_user[email]"
      assert_select "input[name=?][type=password][required]", "organizations_user[password]"
      assert_select "input[name=?][type=password][required]", "organizations_user[password_confirmation]"
    end
    assert_select "form[action=?]", tenant_google_sign_up_path, false
    assert_select "a[href=?]", tenant_login_path, text: "Log in"

    set_authentication(password_enabled: false)
    configure_google
    set_authentication(google_enabled: true)
    get tenant_signup_path
    assert_select "input[type=password]", false
    assert_select "div[role=separator]"
    assert_select "form[action=?] button", tenant_google_sign_up_path, text: "Continue with Google"
  end

  test "with only Google open the screen is the Google button; with no way open, unavailable" do
    configure_google
    set_authentication(sign_up_enabled: true, google_enabled: true)

    with_mail_unconfigured do
      get tenant_signup_path
      assert_select "form[action=?]", tenant_signup_path, false
      assert_select "div[role=separator]", false
      assert_select "form[action=?] button", tenant_google_sign_up_path, text: "Continue with Google"
      assert_select "[role=note]", false

      ENV.delete("GOOGLE_CLIENT_ID")
      get tenant_signup_path
      assert_response :success
      assert_select "[role=note]", /Sign up is unavailable at the moment/
      assert_select "form[action=?]", tenant_google_sign_up_path, false
    end

    set_authentication(password_enabled: true, email_code_enabled: false)
    get tenant_signup_path
    assert_select "form[action=?]", tenant_signup_path
  end

  test "with the plan full the screen says unavailable and asking for a code sends nothing" do
    configure_google
    set_authentication(sign_up_enabled: true, google_enabled: true)
    fill_plan

    get tenant_signup_path
    assert_select "[role=note]", /Sign up is unavailable at the moment/
    assert_select "form[action=?]", tenant_signup_path, false
    assert_select "form[action=?]", tenant_google_sign_up_path, false

    assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post tenant_signup_path, params: { organizations_user: signup_params } }
    assert_redirected_to tenant_signup_path
  end

  test "an email that has an account here gets the same answer as a new one, and no code" do
    set_authentication(sign_up_enabled: true)

    assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) do
      post tenant_signup_path, params: { organizations_user: signup_params(email: "new@example.com") }
    end
    fresh = [ response.status, response.location, flash.to_hash ]
    assert_redirected_to tenant_registration_email_code_path
    assert_kind_of String, enqueued_jobs.last[:args].last["payload"]
    clear_enqueued_jobs
    cookies.delete("sign_up_code")

    existing = platform_users(:one).email
    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::EmailCode.count } } do
      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) do
        post tenant_signup_path, params: { organizations_user: signup_params(email: existing) }
      end
      assert_kind_of String, enqueued_jobs.last[:args].last["payload"]
      perform_enqueued_jobs
    end
    assert_equal fresh, [ response.status, response.location, flash.to_hash ]
    follow_redirect!
    assert_response :success
    assert_no_match(/already|in use|taken/i, response.body)
    assert_empty ActionMailer::Base.deliveries.select { |mail| mail.to.include?(existing) }

    # Resending answers the same too.
    post tenant_registration_email_code_path
    assert_redirected_to tenant_registration_email_code_path
  end

  test "the queued job carries the staged account only sealed, and no log holds it" do
    set_authentication(sign_up_enabled: true)

    logs = capture_debug_logs do
      post tenant_signup_path, params: { organizations_user: signup_params(first_name: "Augusta", last_name: "Byronesque") }
    end
    arguments = enqueued_jobs.map { |job| job[:args] }.to_json
    sealed = enqueued_jobs.last[:args].last["payload"]
    logs += capture_debug_logs { perform_enqueued_jobs }

    digest = Tenancy::Record.with_tenant("acme") { Organizations::EmailCode.sign_up.last.payload.fetch("password_digest") }
    assert_kind_of String, sealed
    [ digest, "Augusta", "Byronesque" ].each { |value| assert_no_match value, arguments }
    [ digest, "Byronesque", sealed ].each { |value| assert_no_match value, logs }
  end

  test "invalid fields come back under each field, without the password check when it is off" do
    set_authentication(sign_up_enabled: true)
    post tenant_signup_path, params: { organizations_user: signup_params(first_name: "", password: "", password_confirmation: "") }
    assert_response :unprocessable_content
    assert_select "#organizations_user_first_name-error, [id$=first_name-error]"
    assert_select "[id$=password-error]"

    set_authentication(password_enabled: false)
    post tenant_signup_path, params: { organizations_user: signup_params(password: "") }
    assert_redirected_to tenant_registration_email_code_path
  end

  test "asking for a code uses the sign up rate limit" do
    set_authentication(sign_up_enabled: true)
    with_rate_limit_cache do
      10.times { |index| post tenant_signup_path, params: { organizations_user: signup_params(email: "a#{index}@example.com") } }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) do
        post tenant_signup_path, params: { organizations_user: signup_params(email: "late@example.com") }
      end
      assert_redirected_to tenant_signup_path
      assert_equal I18n.t("flash.rate_limited"), flash[:alert]
    end
  end

  private
  def signup_params(**extra)
    { first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", password: "secret123", password_confirmation: "secret123" }.merge(extra)
  end

  def set_authentication(**values)
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:authentication].update(**values) }
  end

  def fill_plan
    Tenancy::Record.with_tenant("acme") do
      (Organizations::User::PLAN_LIMIT - Organizations::User.count).times do |index|
        Organizations::User.create!(first_name: "Fill", last_name: index.to_s, email: "fill#{index}@example.com")
      end
    end
  end
end
