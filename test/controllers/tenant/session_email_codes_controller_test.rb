require "test_helper"

class Tenant::SessionEmailCodesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! "acme.conectar.localhost"
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
    Platform::EmailCode.delete_all
  end

  test "the login page offers the code and, without mail, says it is unavailable on the code screen" do
    get tenant_login_path
    assert_select "a[href=?]", new_tenant_session_email_code_path, text: "Get a code by email"
    assert_select "a[href*=signup]", false

    with_mail_unconfigured do
      get tenant_login_path
      assert_select "[role=note]", false
      assert_select "a[href=?]", new_tenant_session_email_code_path
      get new_tenant_session_email_code_path
      assert_response :success
      assert_select "[role=note]", /unavailable at the moment/
      post tenant_session_email_code_path, params: { email: "one@example.com" }
      assert_response :not_found
    end
  end

  test "the code screens carry the activity window, the neutral line and the countdown" do
    freeze_time
    get new_tenant_session_email_code_path
    assert_select "h1", "Get a code by email"
    assert_select "[data-auth-window=activity][aria-hidden=true]"

    post tenant_session_email_code_path, params: { email: "nobody@example.com" }
    follow_redirect!
    assert_select "[data-auth-window=activity][aria-hidden=true]"
    assert_select "header p", "If there is an account with nobody@example.com, we sent a 6-digit code. It works only in this browser."
    assert_select "[data-controller=ui--code-input] input[name=code]"
    assert_select "button[data-resend-countdown-seconds-value=?]", "60"

    travel 61.seconds do
      get tenant_session_email_code_path
      assert_select "button[data-resend-countdown-seconds-value=?]", "0"
    end
  end

  test "asking for a code answers the same for a member and for a stranger" do
    freeze_time
    answers = [ "one@example.com", "nobody@example.com" ].map do |email|
      reset!
      host! "acme.conectar.localhost"
      post tenant_session_email_code_path, params: { email: }
      status, location = response.status, response.location
      follow_redirect!
      [ status, location, response.status, response.body.gsub(email, "EMAIL").gsub(/nonce="[^"]*"|csp-nonce" content="[^"]*"/, "") ]
    end

    assert_equal answers.first, answers.last
    assert_equal "http://acme.conectar.localhost/login/code", answers.first[1]
  end

  test "a list of addresses is never mailed and answers like a stranger" do
    post tenant_session_email_code_path, params: { email: "nobody@example.com" }
    reference = [ response.status, response.location ]

    reset!
    host! "acme.conectar.localhost"
    assert_no_difference -> { ActionMailer::Base.deliveries.size } do
      perform_enqueued_jobs { post tenant_session_email_code_path, params: { email: "one@example.com, other@example.com" } }
    end

    assert_equal reference, [ response.status, response.location ]
  end

  test "the code signs in to the tenant and verifies the cloned email" do
    request_code "one@example.com"

    assert_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Session.count } }, +1 do
      patch tenant_session_email_code_path, params: { code: delivered_code }
    end

    assert_redirected_to "http://acme.conectar.localhost/"
    assert cookies[:session_token]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
    Tenancy::Record.with_tenant("acme") do
      assert_predicate Organizations::User.find_by!(email: "one@example.com"), :email_verified?
    end
  end

  test "entering by code stamps the tenant session as freshly authenticated" do
    request_code "one@example.com"

    patch tenant_session_email_code_path, params: { code: delivered_code }

    Tenancy::Record.with_tenant("acme") do
      assert_predicate Organizations::Session.last, :recently_authenticated?
    end
  end

  test "the owner of an environment created without a password enters by code" do
    destroy_tenant "acme"
    Platform::Organization.delete_all
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    provision_organization(user, "acme")
    request_code user.email

    patch tenant_session_email_code_path, params: { code: delivered_code }

    assert_redirected_to "http://acme.conectar.localhost/"
    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: user.email)
      assert_not_predicate owner, :password_set?
      assert owner.groups.exists?(identifier: "owners")
    end
  end

  test "the owner of an environment created by a Google-only user enters by code" do
    destroy_tenant "acme"
    Platform::Organization.delete_all
    profile = Platform::Identity::Profile.from(OmniAuth::AuthHash.new(
      provider: "google_oauth2", uid: "sub-g",
      extra: { id_info: { sub: "sub-g", email: "gonly@example.com", email_verified: true, given_name: "Grace", family_name: "Hopper" } }
    ))
    user = Platform::Identity.resolve(profile).user
    provision_organization(user, "acme")
    request_code user.email

    patch tenant_session_email_code_path, params: { code: delivered_code }

    assert_redirected_to "http://acme.conectar.localhost/"
    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: user.email)
      assert_not_predicate owner, :password_set?
      assert_predicate owner, :email_verified?
    end
  end

  test "an unverified member created by the owner verifies the email and keeps the password" do
    digest = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Bob", last_name: "Legacy", email: "bob@example.com", password: "secret123").password_digest
    end
    request_code "bob@example.com"

    patch tenant_session_email_code_path, params: { code: delivered_code }

    assert cookies[:session_token]
    Tenancy::Record.with_tenant("acme") do
      bob = Organizations::User.find_by!(email: "bob@example.com")
      assert_predicate bob, :email_verified?
      assert_equal digest, bob.password_digest
    end
  end

  test "a wrong code does not sign in" do
    request_code "one@example.com"

    patch tenant_session_email_code_path, params: { code: delivered_code == "000000" ? "000001" : "000000" }

    assert_redirected_to tenant_session_email_code_path
    assert_nil cookies[:session_token].presence
  end

  test "the portal cookie of the same flow does not work on the tenant" do
    host! "conectar.localhost"
    perform_enqueued_jobs { post session_email_code_url, params: { email: "one@example.com" } }
    portal_code = delivered_code
    portal_cookie = cookies["sign_in_code"]
    host! "acme.conectar.localhost"
    reset!
    host! "acme.conectar.localhost"
    cookies["sign_in_code"] = portal_cookie

    patch tenant_session_email_code_path, params: { code: portal_code }

    assert_nil cookies[:session_token].presence
  end

  test "a code requested on the tenant does not work on the portal" do
    request_code "one@example.com"
    code = delivered_code
    cookie = cookies["sign_in_code"]

    host! "conectar.localhost"
    reset!
    host! "conectar.localhost"
    cookies["sign_in_code"] = cookie
    patch session_email_code_url, params: { code: }

    assert_nil cookies[:session_token].presence
  end

  test "the portal session cookie does not authenticate the tenant" do
    sign_in_as platform_users(:one)

    get tenant_account_path

    assert_redirected_to tenant_login_path(host: "acme.conectar.localhost")
  end

  test "the api ignores the email code" do
    request_code "one@example.com"

    post "/api/tokens", params: { email: "one@example.com", password: delivered_code }, as: :json

    assert_response :unauthorized
  end

  test "the cooldown applies to resend" do
    with_rate_limit_cache do
      assert_enqueued_jobs(1, only: Authentication::EmailCodeJob) { post tenant_session_email_code_path, params: { email: "one@example.com" } }
      assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) { post tenant_session_email_code_path }
      assert_redirected_to tenant_session_email_code_path
    end
  end

  test "with the code turned off none of its screens exist and the login drops the button" do
    request_code(platform_users(:one).email)
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:authentication].update(email_code_enabled: false) }

    get tenant_login_path
    assert_select "a[href=?]", new_tenant_session_email_code_path, false
    get new_tenant_session_email_code_path
    assert_response :not_found
    get tenant_session_email_code_path
    assert_response :not_found
    assert_no_enqueued_jobs(only: Authentication::EmailCodeJob) do
      post tenant_session_email_code_path, params: { email: platform_users(:one).email }
    end
    assert_response :not_found
    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::Session.count } } do
      patch tenant_session_email_code_path, params: { code: delivered_code }
    end
    assert_response :not_found
    assert_nil cookies[:session_token]
  end

  private
  def request_code(email)
    perform_enqueued_jobs { post tenant_session_email_code_path, params: { email: } }
  end
end
