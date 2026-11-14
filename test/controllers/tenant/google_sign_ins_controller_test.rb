require "test_helper"

class Tenant::GoogleSignInsControllerTest < ActionDispatch::IntegrationTest
  include GoogleTestHelper

  self.use_transactional_tests = false

  setup do
    configure_google
    @creator = platform_users(:one).verify_email!
    provision_organization(@creator, "acme")
    tenant { Organizations::Setting[:authentication].update(google_enabled: true) }
  end

  teardown { destroy_tenant "acme" }

  test "starts with a signed intent, a host-only verifier and only the intent on the way to the apex" do
    freeze_time do
      post_to_tenant tenant_google_sign_in_path
      uri = URI.parse(response.location)
      cookie = Array(headers["Set-Cookie"]).join("\n")

      assert_response :see_other
      assert_equal [ "conectar.localhost", identity_entry_path("google_oauth2") ], [ uri.host, uri.path ]
      assert_equal %w[ intent ], URI.decode_www_form(uri.query).map(&:first)
      assert_match(/google_verifier=.*; path=\/; expires=#{Regexp.escape(10.minutes.from_now.httpdate)}; httponly; samesite=lax/i, cookie)
      assert_no_match(/domain=/i, cookie)
      assert_equal "no-store", headers["Cache-Control"]
      assert_equal "no-referrer", headers["Referrer-Policy"]
      assert_match(/intent=\[FILTERED\]/, response.filtered_location)

      claims = Authentication::Handoff.verify_intent(URI.decode_www_form(uri.query).to_h.fetch("intent"))
      assert_equal %w[ acme sign_in ], claims.values_at("slug", "purpose")
      assert_equal Authentication::Handoff.challenge_for(signed_cookie(:google_verifier)), claims["challenge"]
      assert_in_delta 10.minutes.from_now.to_f, claims["expires_at"], 1
    end
  end

  test "starting needs the CSRF token" do
    ActionController::Base.allow_forgery_protection = true

    post_to_tenant tenant_google_sign_in_path
    assert_response :unprocessable_content
    assert_nil cookies[:google_verifier]
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "does not start, show or consume while the option is off or the credentials are missing" do
    token = google_proof
    verifier = cookies[:google_verifier]
    tenant { Organizations::Setting[:authentication].update(google_enabled: false) }
    post_to_tenant tenant_google_sign_in_path
    assert_response :not_found
    assert_nil headers["Location"]
    assert_equal verifier, cookies[:google_verifier]
    get tenant_login_url(host: tenant_host)
    assert_select "form[action=?]", tenant_google_sign_in_path, false

    tenant { Organizations::Setting[:authentication].update(google_enabled: true) }
    get tenant_login_url(host: tenant_host)
    assert_select "form[action=?] button", tenant_google_sign_in_path, text: "Continue with Google"

    ENV.delete("GOOGLE_CLIENT_ID")
    post_to_tenant tenant_google_sign_in_path
    assert_response :not_found
    get tenant_login_url(host: tenant_host)
    assert_select "form[action=?]", tenant_google_sign_in_path, false
    assert_rejection(token, :unavailable, spent: 1)
  end

  test "signs in the user the sub is linked to, with the common session and no recent authentication" do
    user = tenant { Organizations::User.find_by!(email: @creator.email) }
    tenant { user.identities.create!(provider: "google_oauth2", uid: "sub-1") }

    assert_difference -> { tenant { Organizations::Session.count } }, 1 do
      round_trip(sub: "sub-1", email: "other@example.com", email_verified: nil)
    end

    assert_redirected_to tenant_root_path
    assert_equal "no-store", headers["Cache-Control"]
    assert cookies[:google_verifier].blank?
    assert cookies[:session_token]
    assert_equal "#{consume_tenant_google_sign_in_path}?token=[FILTERED]", request.filtered_path
    tenant do
      session = Organizations::Session.last
      assert_equal user, session.organizations_user
      refute session.recently_authenticated?
      assert_equal({ "method" => "google" }, Organizations::AuditEvent.find_by!(action: "session.signed_in").metadata)
      assert_equal 1, Organizations::Identity.count
    end
  end

  test "the first link needs the verified local email and the verified claim, and stands with the session" do
    assert_difference -> { tenant { Organizations::Session.count } }, 1 do
      assert_difference -> { tenant { Organizations::Identity.count } }, 1 do
        round_trip(sub: "sub-1", email: @creator.email.upcase)
      end
    end
    assert_redirected_to tenant_root_path

    tenant { Organizations::Identity.delete_all }
    cookies.delete("session_token")
    [ false, nil, "true" ].each do |claim|
      round_trip(sub: "sub-2", email: @creator.email, email_verified: claim)
      assert_generic_failure
    end
    assert_equal 0, tenant { Organizations::Identity.count }

    tenant { Organizations::User.find_by!(email: @creator.email).update!(email_verified_at: nil) }
    round_trip(sub: "sub-2", email: @creator.email)
    assert_generic_failure
    assert_equal 0, tenant { Organizations::Identity.count }
  end

  test "an email without an account goes back to the login with the generic message and creates nothing" do
    counts = -> { tenant { [ Organizations::User.count, Organizations::Identity.count, Organizations::Membership.count ] } }
    before = counts.call

    round_trip(sub: "sub-1", email: "nobody@example.com")

    assert_generic_failure
    assert_equal before, counts.call
    assert_equal 1, tenant { Organizations::AuditEvent.where(action: "session.google_rejected").count }
  end

  test "a sub linked to someone else does not move and never opens the session of the email owner" do
    other = tenant { Organizations::User.create!(first_name: "Bob", last_name: "B", email: "bob@example.com", email_verified_at: Time.current) }
    tenant { other.identities.create!(provider: "google_oauth2", uid: "sub-1") }

    round_trip(sub: "sub-1", email: @creator.email)

    assert_redirected_to tenant_root_path
    tenant do
      assert_equal other, Organizations::Session.last.organizations_user
      assert_equal [ [ other.id, "sub-1" ] ], Organizations::Identity.pluck(:organizations_user_id, :uid)
    end
  end

  test "a proof is spent once, even when it cannot open a session" do
    token = google_proof(email: "nobody@example.com", sub: "sub-1")
    assert_rejection(token, :unresolved, spent: 1)

    cookies[:google_verifier] = nil
    token = google_proof
    original = cookies[:google_verifier]
    get_consumption(token)
    assert_redirected_to tenant_root_path
    cookies.delete("session_token")
    cookies[:google_verifier] = original
    assert_rejection(token, :replayed)
  end

  test "rejects a missing, changed or another browser's verifier without spending the proof" do
    token = google_proof
    cookies.delete("google_verifier")
    assert_rejection(token, :missing_verifier)

    start_google
    assert_rejection(token, :wrong_browser)
  end

  test "rejects expired, other-tenant, altered and dashboard proofs" do
    token = google_proof
    travel 31.seconds
    assert_rejection(token, :expired)

    challenge = google_challenge
    assert_rejection(Authentication::Handoff.issue_google(purpose: "sign_in", slug: "other", sub: "sub-1", email: @creator.email, email_verified: true, challenge:), :invalid_token)

    challenge = google_challenge
    changed = google_proof_for(challenge)
    changed[0] = changed[0] == "a" ? "b" : "a"
    assert_rejection(changed, :invalid_token)

    challenge = google_challenge
    assert_rejection(Authentication::Handoff.issue(slug: "acme", email: @creator.email, challenge:), :invalid_token)
  end

  test "a connect proof does not open a session" do
    challenge = google_challenge
    proof = Authentication::Handoff.issue_google(purpose: "connect", slug: "acme", sub: "sub-1", challenge:, session_id: 1, user_id: 1)

    assert_rejection(proof, :invalid_token)
  end

  test "an intent is not a proof and a proof is not an intent" do
    intent = start_google
    verifier = cookies[:google_verifier]
    assert_rejection(intent, :invalid_token)

    cookies[:google_verifier] = verifier
    assert_nil Authentication::Handoff.verify_intent(google_proof)
    assert_nil Authentication::Handoff.verify_intent(handoff_proof_as_intent)
  end

  test "an intent of another tenant returns to that tenant, which only opens its own proofs" do
    host! tenant_host
    other = Authentication::Handoff.issue_intent(slug: "other", challenge: Authentication::Handoff.challenge_for("v"))
    mock_google(sub: "sub-1", email: @creator.email)
    host! "conectar.localhost"

    post "/auth/google_oauth2?#{{ intent: other }.to_query}"
    follow_redirect!

    assert_match %r{\Ahttp://other\.conectar\.localhost/login/google/consume\?token=}, response.location
    assert_nil Authentication::Handoff.verify(Rack::Utils.parse_query(URI(response.location).query)["token"], slug: "acme", verifier: "v", origin: "google").first
  end

  test "a Google proof does not open the dashboard consumption" do
    token = google_proof

    get consume_tenant_handoff_path(token:)

    assert_redirected_to tenant_login_path
    assert_nil cookies[:session_token]
  end

  test "turning the option off between start and consumption prevents the session" do
    token = google_proof
    tenant { Organizations::Setting[:authentication].update(google_enabled: false) }

    assert_rejection(token, :unavailable, spent: 1)
  end

  test "the tenant flow ignores a portal session at the apex and never connects the portal account" do
    sign_in_as(@creator)
    intent = start_google
    mock_google(sub: "sub-1", email: @creator.email)
    host! "conectar.localhost"

    assert_no_difference -> { Platform::Identity.count } do
      post "/auth/google_oauth2?#{{ intent: }.to_query}"
      follow_redirect!
    end

    assert_match %r{\Ahttp://acme\.conectar\.localhost/login/google/consume\?token=}, response.location
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
  end

  test "an invalid, altered, expired, foreign-purpose or foreign-tenant intent never falls into the portal flow" do
    sign_in_as(@creator)
    mock_google(sub: "sub-1", email: @creator.email)
    host! "conectar.localhost"

    [ "0" * 64, "junk", tampered_intent, other_purpose_intent, handoff_proof_as_intent ].each do |intent|
      assert_no_difference -> { Platform::Identity.count } do
        assert_no_difference -> { Platform::Session.count } do
          post "/auth/google_oauth2?#{{ intent: }.to_query}"
          follow_redirect!
        end
      end
      assert_redirected_to login_url
      assert_equal "We could not sign you in with Google. Try again or use another method", flash[:alert]
    end

    intent = start_google
    host! "conectar.localhost"
    travel Authentication::Handoff::VERIFIER_TTL + 1.second
    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    assert_redirected_to login_url
    assert_equal 0, Platform::Identity.count
  end

  test "a provider failure in the tenant flow ends at the tenant's login" do
    intent = start_google
    OmniAuth.config.mock_auth[:google_oauth2] = :access_denied
    host! "conectar.localhost"

    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    assert_redirected_to "/auth/failure"
    follow_redirect!
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
    assert_nil flash[:alert]
    assert_equal tenant_host, URI(response.location).host

    host! tenant_host
    get response.location
    assert_generic_failure
    assert cookies[:google_verifier].blank?
  end

  test "a portal failure never reuses the intent of an earlier, unfinished tenant failure" do
    intent = start_google
    OmniAuth.config.mock_auth[:google_oauth2] = :access_denied
    host! "conectar.localhost"
    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    assert_redirected_to "/auth/failure"

    post "/auth/google_oauth2"
    follow_redirect!
    follow_redirect!
    assert_redirected_to login_url
    assert_equal "We could not sign you in with Google. Try again or use another method", flash[:alert]
  end

  test "a provider failure without a valid intent stays at the portal's login" do
    intent = start_google
    travel Authentication::Handoff::VERIFIER_TTL + 1.second
    OmniAuth.config.mock_auth[:google_oauth2] = :access_denied
    host! "conectar.localhost"

    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    follow_redirect!
    assert_redirected_to login_url
    assert_equal "We could not sign you in with Google. Try again or use another method", flash[:alert]
  end

  test "an intent of an unknown purpose returns no proof and never reaches a tenant, after the callback or a failure" do
    sign_in_as(@creator)
    mock_google(sub: "sub-1", email: @creator.email)
    intent = Authentication::Handoff.issue_intent(slug: "acme", challenge: Authentication::Handoff.challenge_for("v"), purpose: "link")
    host! "conectar.localhost"

    [ OmniAuth.config.mock_auth[:google_oauth2], :access_denied ].each do |auth|
      OmniAuth.config.mock_auth[:google_oauth2] = auth
      assert_no_difference -> { Platform::Identity.count } do
        assert_no_difference -> { Platform::Session.count } do
          post "/auth/google_oauth2?#{{ intent: }.to_query}"
          follow_redirect!
          follow_redirect! if response.location.end_with?("/auth/failure")
        end
      end
      assert_redirected_to login_url
      assert_equal "We could not sign you in with Google. Try again or use another method", flash[:alert]
    end
  end

  test "the apex entry shows the forwarding form only for a live intent" do
    intent = start_google
    host! "conectar.localhost"

    get identity_entry_path("google_oauth2", intent:)
    assert_response :success
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "same-origin", headers["Referrer-Policy"]
    assert_select "form[action=?][method=post]", "/auth/google_oauth2?#{{ intent: }.to_query}"

    get identity_entry_path("google_oauth2", intent: "0" * 64)
    assert_redirected_to login_path
    get identity_entry_path("google_oauth2", intent: handoff_proof_as_intent)
    assert_redirected_to login_path
    get identity_entry_path("google_oauth2")
    assert_redirected_to login_path
  end

  test "the entry form starts OAuth with the token and the apex origin, never with a null origin" do
    ActionController::Base.allow_forgery_protection = true
    intent = start_google_with_token
    mock_google(sub: "sub-1", email: @creator.email)
    host! "conectar.localhost"
    get identity_entry_path("google_oauth2", intent:)
    action = css_select("form[method=post]").first["action"]
    token = css_select("form input[name=authenticity_token]").first["value"]

    post action, params: { authenticity_token: token }, headers: { "Origin" => "http://conectar.localhost" }
    assert_equal "/auth/google_oauth2/callback", URI.parse(response.location).path

    post action, params: { authenticity_token: token }, headers: { "Origin" => "null" }
    assert_equal "/auth/failure", URI.parse(response.location).path
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "consumption limits requests per IP and deletes the verifier" do
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ip = { "REMOTE_ADDR" => "203.0.113.5" }
    host! tenant_host
    10.times { get consume_tenant_google_sign_in_path(token: "invalid"), headers: ip }
    token = google_proof

    get consume_tenant_google_sign_in_path(token:), headers: ip

    assert_redirected_to tenant_login_path
    assert_equal I18n.t("flash.rate_limited"), flash[:alert]
    assert cookies[:google_verifier].blank?
    assert_nil cookies[:session_token]
  ensure
    Rails.cache = previous_cache
  end

  private

  def tenant(&) = Tenancy::Record.with_tenant("acme", &)

  def tenant_host = "acme.conectar.localhost"

  def post_to_tenant(path)
    host! tenant_host
    post path
  end

  def start_google
    host! tenant_host
    post tenant_google_sign_in_path
    Rack::Utils.parse_query(URI.parse(response.location).query).fetch("intent")
  end

  # The tenant's login page gives the button its token, as a browser would see it.
  def start_google_with_token
    host! tenant_host
    get tenant_login_path
    post tenant_google_sign_in_path, params: { authenticity_token: css_select("form[action='#{tenant_google_sign_in_path}'] input[name=authenticity_token]").first["value"] }
    Rack::Utils.parse_query(URI.parse(response.location).query).fetch("intent")
  end

  def tampered_intent
    intent = Authentication::Handoff.issue_intent(slug: "acme", challenge: Authentication::Handoff.challenge_for("v"))
    intent.dup.tap { |token| token[5] = token[5] == "a" ? "b" : "a" }
  end

  def other_purpose_intent
    Authentication::Handoff.issue_intent(slug: "acme", challenge: Authentication::Handoff.challenge_for("v"), purpose: "link")
  end

  def handoff_proof_as_intent
    Authentication::Handoff.issue(slug: "acme", email: @creator.email, challenge: Authentication::Handoff.challenge_for("v"))
  end

  # The whole trip: tenant, apex entry, OAuth (simulated), apex callback, then the tenant's consumption.
  def round_trip(sub:, email:, email_verified: true)
    intent = start_google
    mock_google(sub:, email:, email_verified:)
    host! "conectar.localhost"
    get identity_entry_path("google_oauth2", intent:)
    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    assert_response :redirect
    host! tenant_host
    get response.location
  end

  def google_challenge
    start_google
    Authentication::Handoff.challenge_for(signed_cookie(:google_verifier))
  end

  def google_proof_for(challenge, sub: "sub-1", email: @creator.email)
    Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", sub:, email:, email_verified: true, challenge:)
  end

  def google_proof(sub: "sub-1", email: @creator.email)
    google_proof_for(google_challenge, sub:, email:)
  end

  def signed_cookie(name)
    ActionDispatch::TestRequest.create.cookie_jar.tap { |jar| jar[name] = cookies[name] }.signed[name]
  end

  def get_consumption(token)
    host! tenant_host
    get consume_tenant_google_sign_in_path(token:)
  end

  def assert_generic_failure
    assert_redirected_to tenant_login_path
    assert_equal "invalid_credentials", flash[:auth_error]
    assert_nil cookies[:session_token]
    follow_redirect!
    assert_select "[role=alert]", "Incorrect email or password."
  end

  def assert_rejection(token, reason, spent: 0)
    assert_difference -> { tenant { Organizations::HandoffConsumption.count } }, spent do
      assert_no_difference -> { tenant { Organizations::Session.count } } do
        get_consumption(token)
      end
    end

    assert_redirected_to tenant_login_path
    assert_equal "invalid_credentials", flash[:auth_error]
    assert_nil cookies[:session_token]
    assert cookies[:google_verifier].blank?
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
    event = tenant { Organizations::AuditEvent.where(action: "session.google_rejected").last }
    assert_equal({ "reason" => reason.to_s }, event.metadata)
    assert_equal [ "failure", nil, nil, "system" ], [ event.outcome, event.actor_type, event.actor_id, event.actor_label ]
  end
end
