require "test_helper"

class Tenant::GoogleSignUpsControllerTest < ActionDispatch::IntegrationTest
  include GoogleTestHelper

  self.use_transactional_tests = false

  setup do
    configure_google
    @creator = platform_users(:one).verify_email!
    provision_organization(@creator, "acme")
    tenant { assert Organizations::Setting[:authentication].update(google_enabled: true, sign_up_enabled: true) }
  end

  teardown { destroy_tenant "acme", "other" }

  test "starts with a signed sign_up intent and a verifier of its own" do
    post_to_tenant tenant_google_sign_up_path
    uri = URI.parse(response.location)

    assert_response :see_other
    assert_equal [ "conectar.localhost", identity_entry_path("google_oauth2") ], [ uri.host, uri.path ]
    claims = Authentication::Handoff.verify_intent(URI.decode_www_form(uri.query).to_h.fetch("intent"))
    assert_equal %w[ acme sign_up ], claims.values_at("slug", "purpose")
    assert_equal Authentication::Handoff.challenge_for(signed_cookie(:google_sign_up_verifier)), claims["challenge"]
    assert_nil cookies[:google_verifier]
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
  end

  test "the whole trip creates a verified account in members, links the sub, opens the session and records the sign up" do
    assert_difference [ -> { tenant { Organizations::User.count } }, -> { tenant { Organizations::Identity.count } }, -> { tenant { Organizations::Session.count } } ], 1 do
      round_trip(sub: "sub-new", email: "ada@example.com")
    end

    assert_redirected_to tenant_root_path
    assert cookies[:session_token]
    assert cookies[:google_sign_up_verifier].blank?
    tenant do
      user = Organizations::User.find_by!(email: "ada@example.com")
      assert_equal [ "Ada", "Lovelace" ], [ user.first_name, user.last_name ]
      assert user.email_verified?
      assert_not user.password_set?
      assert_equal %w[ members ], user.groups.pluck(:identifier)
      assert_equal [ "sub-new" ], user.identities.pluck(:uid)
      assert_equal user, Organizations::Session.last.organizations_user
      event = Organizations::AuditEvent.find_by!(action: "account.signed_up")
      assert_equal [ user.id, { "method" => "google" } ], [ event.auditable_id, event.metadata ]
    end
    assert_equal 0, Platform::User.where(email: "ada@example.com").count
    assert_equal 0, Platform::Identity.count
  end

  test "a linked sub, an existing email or an unverified email get the same generic refusal and create nothing" do
    tenant { Organizations::User.find_by!(email: @creator.email).identities.create!(provider: "google_oauth2", uid: "sub-owner") }
    answers = []

    [ { sub: "sub-owner", email: "new@example.com" }, { sub: "sub-2", email: @creator.email },
      { sub: "sub-3", email: "new@example.com", email_verified: false }, { sub: "sub-4", email: "new@example.com", email_verified: nil } ].each do |claims|
      assert_no_difference [ -> { tenant { Organizations::User.count } }, -> { tenant { Organizations::Identity.count } }, -> { tenant { Organizations::Session.count } } ] do
        round_trip(**claims)
      end
      answers << [ response.status, response.location, flash[:alert] ]
      assert_nil cookies[:session_token].presence
    end

    assert_equal 1, answers.uniq.size
    assert_equal [ 302, "http://acme.conectar.localhost/signup", "We could not create your account with Google. Try again or sign up another way" ], answers.first
    follow_redirect!
    assert_no_match(/already (linked|registered|exists|in use)|in use/i, response.body)
    tenant do
      events = Organizations::AuditEvent.where(action: "session.google_sign_up_rejected").order(:id)
      assert_equal %w[ unavailable_account unavailable_account unverified unverified ], events.map { it.metadata["reason"] }
      assert events.none? { |event| event.metadata.to_json.include?("@") || event.auditable_label.to_s.include?("@") }
      assert_equal [ "sub-owner" ], Organizations::Identity.pluck(:uid)
    end
  end

  test "sign-in, connect and other tenants' proofs never open the sign up, and a sign-up proof is spent once" do
    challenge = google_challenge
    sign_in = Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", sub: "s", email: "a@example.com", email_verified: true, challenge:)
    assert_rejection(sign_in, :invalid_token)

    challenge = google_challenge
    connect = Authentication::Handoff.issue_google(purpose: "connect", slug: "acme", sub: "s", session_id: 1, user_id: 1, challenge:)
    assert_rejection(connect, :invalid_token)

    challenge = google_challenge
    assert_rejection(sign_up_proof(challenge, slug: "other"), :invalid_token)

    token = sign_up_proof(google_challenge)
    verifier = cookies[:google_sign_up_verifier]
    get_consumption(token)
    assert_redirected_to tenant_root_path
    sign_out_tenant
    cookies[:google_sign_up_verifier] = verifier
    assert_rejection(token, :replayed, spent: 0)
  end

  test "a missing or another browser's verifier refuses" do
    token = sign_up_proof(google_challenge)
    cookies.delete("google_sign_up_verifier")
    assert_rejection(token, :missing_verifier)

    token = sign_up_proof(google_challenge)
    start_google
    assert_rejection(token, :wrong_browser)
  end

  test "a sign-up proof opens neither the sign-in nor the connect consumption" do
    token = sign_up_proof(google_challenge)
    cookies[:google_verifier] = cookies[:google_sign_up_verifier]
    assert_no_difference [ -> { tenant { Organizations::User.count } }, -> { tenant { Organizations::Session.count } } ] do
      get consume_tenant_google_sign_in_path(token:)
    end
    assert_redirected_to tenant_login_path
    assert_equal({ "reason" => "invalid_token" }, tenant { Organizations::AuditEvent.where(action: "session.google_rejected").last.metadata })

    token = sign_up_proof(google_challenge)
    verifier = cookies[:google_sign_up_verifier]
    post tenant_login_path, params: { email: @creator.email, password: "password" }
    cookies[:google_connect_verifier] = verifier
    assert_no_difference -> { tenant { Organizations::Identity.count } } do
      get consume_tenant_account_google_path(token:)
    end
    assert_equal({ "reason" => "invalid_token" }, tenant { Organizations::AuditEvent.where(action: "session.google_connect_rejected").last.metadata })
  end

  test "Google off or without credentials closes both routes, even with sign up on; password and code off do not" do
    tenant { assert Organizations::Setting[:authentication].update(password_enabled: false, email_code_enabled: true) }
    post_to_tenant tenant_google_sign_up_path
    assert_response :see_other

    tenant { assert Organizations::Setting[:authentication].update(password_enabled: true, google_enabled: false) }
    post_to_tenant tenant_google_sign_up_path
    assert_response :not_found
    get consume_tenant_google_sign_up_path(token: "x")
    assert_response :not_found

    tenant { assert Organizations::Setting[:authentication].update(google_enabled: true) }
    ENV.delete("GOOGLE_CLIENT_ID")
    post_to_tenant tenant_google_sign_up_path
    assert_response :not_found
  end

  test "a full plan stops the start and the consumption" do
    token = sign_up_proof(google_challenge)
    fill_plan

    assert_rejection(token, :plan_limit, spent: 1)

    post_to_tenant tenant_google_sign_up_path
    assert_redirected_to tenant_signup_path
    assert_nil cookies[:google_sign_up_verifier].presence
  end

  test "a provider failure ends at the tenant's sign up without a proof" do
    intent = start_google
    OmniAuth.config.mock_auth[:google_oauth2] = :access_denied
    host! "conectar.localhost"
    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    follow_redirect!

    uri = URI(response.location)
    assert_equal [ "acme.conectar.localhost", consume_tenant_google_sign_up_path, nil ], [ uri.host, uri.path, uri.query ]
    host! tenant_host
    get response.location
    assert_redirected_to tenant_signup_path
    assert_nil cookies[:session_token]
  end

  test "an altered or expired sign_up intent never falls into the portal flow" do
    sign_in_as(@creator)
    mock_google(sub: "sub-1", email: @creator.email)
    intent = start_google
    host! "conectar.localhost"
    altered = intent.dup.tap { |token| token[5] = token[5] == "a" ? "b" : "a" }

    assert_no_difference [ -> { Platform::Identity.count }, -> { Platform::Session.count }, -> { Platform::User.count } ] do
      post "/auth/google_oauth2?#{{ intent: altered }.to_query}"
      follow_redirect!
      assert_redirected_to login_url
      travel Authentication::Handoff::VERIFIER_TTL + 1.second
      post "/auth/google_oauth2?#{{ intent: }.to_query}"
      follow_redirect!
      assert_redirected_to login_url
    end
  end

  test "consumption and start are rate limited and drop the verifier" do
    with_rate_limit_cache do
      ip = { "REMOTE_ADDR" => "203.0.113.7" }
      host! tenant_host
      10.times { get consume_tenant_google_sign_up_path(token: "invalid"), headers: ip }
      get consume_tenant_google_sign_up_path(token: "invalid"), headers: ip
      assert_redirected_to tenant_signup_path
      assert_equal I18n.t("flash.rate_limited"), flash[:alert]

      10.times { post tenant_google_sign_up_path, headers: ip }
      post tenant_google_sign_up_path, headers: ip
      assert_redirected_to tenant_signup_path
      assert cookies[:google_sign_up_verifier].blank?
    end
  end

  test "a rate limited consumption drops a live verifier and goes back to /signup with the toast" do
    with_rate_limit_cache do
      ip = { "REMOTE_ADDR" => "203.0.113.8" }
      host! tenant_host
      10.times { get consume_tenant_google_sign_up_path(token: "invalid"), headers: ip }
      token = sign_up_proof(google_challenge)
      assert cookies[:google_sign_up_verifier].present?

      assert_no_difference -> { tenant { Organizations::User.count } } do
        get consume_tenant_google_sign_up_path(token:), headers: ip
      end
      assert_redirected_to tenant_signup_path
      assert_equal I18n.t("flash.rate_limited"), flash[:alert]
      assert cookies[:google_sign_up_verifier].blank?
      assert_equal "no-store", headers["Cache-Control"]
      assert_equal "no-referrer", headers["Referrer-Policy"]
    end
  end

  private
  def tenant(&) = Tenancy::Record.with_tenant("acme", &)
  def tenant_host = "acme.conectar.localhost"

  def post_to_tenant(path)
    host! tenant_host
    post path
  end

  def start_google
    post_to_tenant tenant_google_sign_up_path
    Rack::Utils.parse_query(URI.parse(response.location).query).fetch("intent")
  end

  def round_trip(sub:, email:, email_verified: true)
    intent = start_google
    mock_google(sub:, email:, email_verified:)
    host! "conectar.localhost"
    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    assert_match %r{\Ahttp://acme\.conectar\.localhost/signup/google/consume\?token=}, response.location
    host! tenant_host
    get response.location
  end

  def google_challenge
    start_google
    Authentication::Handoff.challenge_for(signed_cookie(:google_sign_up_verifier))
  end

  def sign_up_proof(challenge, slug: "acme")
    Authentication::Handoff.issue_google(purpose: "sign_up", slug:, challenge:, sub: "sub-new", email: "ada@example.com",
      email_verified: true, first_name: "Ada", last_name: "Lovelace")
  end

  def signed_cookie(name)
    ActionDispatch::TestRequest.create.cookie_jar.tap { |jar| jar[name] = cookies[name] }.signed[name]
  end

  def get_consumption(token)
    host! tenant_host
    get consume_tenant_google_sign_up_path(token:)
  end

  def sign_out_tenant
    delete tenant_logout_path
    cookies.delete("session_token")
  end

  def fill_plan
    tenant do
      (Organizations::User::PLAN_LIMIT - Organizations::User.count).times do |index|
        Organizations::User.create!(first_name: "Fill", last_name: index.to_s, email: "fill#{index}@example.com")
      end
    end
  end

  def assert_rejection(token, reason, spent: 0)
    assert_difference -> { tenant { Organizations::HandoffConsumption.count } }, spent do
      assert_no_difference [ -> { tenant { Organizations::User.count } }, -> { tenant { Organizations::Session.count } } ] do
        get_consumption(token)
      end
    end
    assert_redirected_to tenant_signup_path
    assert_nil cookies[:session_token].presence
    assert cookies[:google_sign_up_verifier].blank?
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal({ "reason" => reason.to_s }, tenant { Organizations::AuditEvent.where(action: "session.google_sign_up_rejected").last.metadata })
    assert_equal "no-referrer", headers["Referrer-Policy"]
    assert_equal I18n.t("flash.google_sign_up_failed"), flash[:alert]
    assert_nil flash[:auth_error]
    event = tenant { Organizations::AuditEvent.where(action: "session.google_sign_up_rejected").last }
    assert_equal [ "failure", nil, nil, "system" ], [ event.outcome, event.actor_type, event.actor_id, event.actor_label ]
  end
end
