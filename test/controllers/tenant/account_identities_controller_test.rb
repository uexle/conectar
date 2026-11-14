require "test_helper"

class Tenant::AccountIdentitiesControllerTest < ActionDispatch::IntegrationTest
  include GoogleTestHelper
  include MailTestHelper

  self.use_transactional_tests = false

  setup do
    configure_google
    provision_organization(platform_users(:one).verify_email!, "acme")
    tenant { Organizations::Setting[:authentication].update(google_enabled: true) }
    host! tenant_host
    sign_in_tenant
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "the card offers to connect, asks to confirm first when it is not recent and hides without the option" do
    get tenant_account_url(host: tenant_host)
    assert_select "#account-google form[action=?] button", tenant_account_google_path, text: "Connect Google"

    tenant { Organizations::Session.update_all(authenticated_at: 20.minutes.ago) }
    get tenant_account_url(host: tenant_host)
    assert_select "#account-google form[action=?]", tenant_account_google_path, false
    assert_select "#account-google a[href=?]", new_tenant_account_reauthentication_path(return_to: tenant_account_path(section: "account-security", anchor: "account-security"))

    tenant { Organizations::Setting[:authentication].update(google_enabled: false) }
    get tenant_account_url(host: tenant_host)
    assert_select "#account-google", false
  end

  test "a connected account shows and can be disconnected even with Google off" do
    identity = tenant { user.identities.create!(provider: "google_oauth2", uid: "sub-1") }
    tenant { Organizations::Setting[:authentication].update(google_enabled: false) }
    ENV.delete("GOOGLE_CLIENT_ID")

    get tenant_account_url(host: tenant_host)
    assert_select "#account-google", text: /Connected/
    assert_select "#account-google form[action=?] button", tenant_account_identity_path(identity), text: "Disconnect"

    delete tenant_account_identity_url(identity, host: tenant_host)
    assert_equal 0, tenant { Organizations::Identity.count }
  end

  test "the card explains why the last way in cannot be removed" do
    tenant { user.update_columns(password_digest: nil) }
    tenant { user.identities.create!(provider: "google_oauth2", uid: "sub-1") }
    with_mail_unconfigured { get tenant_account_url(host: tenant_host) }

    assert_select "#account-google p", text: /set a password or verify your email/
  end

  test "starts with an intent tied to this session and user, and a host-only verifier" do
    post tenant_account_google_url(host: tenant_host)
    uri = URI.parse(response.location)
    intent = Rack::Utils.parse_query(uri.query).fetch("intent")
    claims = Authentication::Handoff.verify_intent(intent)

    assert_response :see_other
    assert_equal [ "conectar.localhost", identity_entry_path("google_oauth2") ], [ uri.host, uri.path ]
    assert_equal [ "acme", "connect", tenant { Organizations::Session.last.id }, tenant { user.id } ], claims.values_at("slug", "purpose", "session_id", "user_id")
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
    assert_match(/google_connect_verifier=/, Array(headers["Set-Cookie"]).join)
    assert_no_match(/domain=/i, Array(headers["Set-Cookie"]).join)
  end

  test "a connect intent needs the session and the user, and a sign-in intent never carries the connect purpose" do
    challenge = Authentication::Handoff.challenge_for("v")

    assert_nil Authentication::Handoff.verify_intent(Authentication::Handoff.issue_intent(slug: "acme", challenge:, purpose: "connect"))
    assert Authentication::Handoff.verify_intent(Authentication::Handoff.issue_intent(slug: "acme", challenge:, purpose: "connect", session_id: 1, user_id: 1))
  end

  test "start needs a recent authentication, Google on and a signed-in session" do
    tenant { Organizations::Session.update_all(authenticated_at: 20.minutes.ago) }
    post tenant_account_google_url(host: tenant_host)
    assert_redirected_to new_tenant_account_reauthentication_url(host: tenant_host, return_to: tenant_account_path(section: "account-security", anchor: "account-security"), reason: :connect_google)

    tenant { Organizations::Session.update_all(authenticated_at: Time.current) }
    tenant { Organizations::Setting[:authentication].update(google_enabled: false) }
    post tenant_account_google_url(host: tenant_host)
    assert_response :not_found

    sign_out
    post tenant_account_google_url(host: tenant_host)
    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "connects the sub whatever the email at Google, ends the other sessions, keeps this one and warns by email" do
    tenant { user.sessions.create! }

    assert_difference -> { tenant { Organizations::Identity.count } }, 1 do
      round_trip(sub: "sub-1", email: "someone-else@example.com", email_verified: false)
    end
    assert_enqueued_jobs 1, only: MailDeliveryJob
    tenant { assert_enqueued_email_with IdentityMailer, :connected, args: [ user ] }

    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-security", anchor: "account-security")
    assert_equal "Google connected", flash[:notice]
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
    assert_equal "#{consume_tenant_account_google_path}?token=[FILTERED]", request.filtered_path
    assert cookies[:google_connect_verifier].blank?
    tenant do
      assert_equal [ [ user.id, "sub-1" ] ], Organizations::Identity.pluck(:organizations_user_id, :uid)
      assert_equal 1, user.sessions.count
      assert_equal user.email, Organizations::User.find(user.id).email
    end
    get tenant_account_url(host: tenant_host)
    assert_response :success
  end

  test "a refused connection (another session, stale authentication) sends no email" do
    token = connect_proof
    cookies.delete("session_token")
    sign_in_tenant
    assert_no_enqueued_emails { assert_rejection(token, :other_session) }

    token = connect_proof
    tenant { Organizations::Session.update_all(authenticated_at: 20.minutes.ago) }
    assert_no_enqueued_emails { assert_rejection(token, :not_recent) }
  end

  test "connecting and disconnecting are audited, with the ended sessions recorded like Account sessions do" do
    extra = tenant { user.sessions.create! }
    round_trip(sub: "sub-1", email: "x@example.com")
    identity = tenant { Organizations::Identity.first }
    extra_two = tenant { user.sessions.create! }
    delete tenant_account_identity_url(identity, host: tenant_host)

    events = tenant { Organizations::AuditEvent.where(action: %w[ session.google_connected session.google_disconnected session.revoked ]).order(:id).map { |e| [ e.action, e.outcome, e.metadata ] } }
    assert_equal [ "session.google_connected", "success", { "provider" => "google_oauth2" } ], events[0]
    assert_equal [ "session.revoked", "success", { "count" => 1, "session_ids" => [ extra.id ] } ], events[1]
    assert_equal [ "session.google_disconnected", "success", { "provider" => "google_oauth2" } ], events[2]
    assert_equal [ "session.revoked", "success", { "count" => 1, "session_ids" => [ extra_two.id ] } ], events[3]
    I18n.available_locales.each do |locale|
      %w[ google_connected google_disconnected ].each do |action|
        assert I18n.exists?("activity.sentences.session.#{action}", locale), "#{locale} #{action}"
        assert I18n.exists?("activity.self_sentences.session.#{action}", locale), "#{locale} self #{action}"
      end
    end
  end

  test "starting the connection needs the CSRF token" do
    ActionController::Base.allow_forgery_protection = true

    post tenant_account_google_url(host: tenant_host)
    assert_response :unprocessable_entity
    assert cookies[:google_connect_verifier].blank?

    get tenant_account_url(host: tenant_host)
    token = css_select("#account-google form[action='#{tenant_account_google_path}'] input[name=authenticity_token]").first["value"]
    post tenant_account_google_url(host: tenant_host), params: { authenticity_token: token }
    assert_response :see_other
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "an open portal session in the same browser neither blocks nor is touched by the connection" do
    host! "conectar.localhost"
    post login_url(host: "conectar.localhost"), params: { email: platform_users(:one).email, password: "password" }
    host! tenant_host

    round_trip(sub: "sub-1", email: "x@example.com")

    assert_equal "Google connected", flash[:notice]
    assert_equal 1, tenant { Organizations::Identity.count }
    host! "conectar.localhost"
    get account_url(host: "conectar.localhost")
    assert_response :success
  end

  test "no mail is queued without a configured mailer" do
    with_mail_unconfigured do
      assert_no_enqueued_jobs { round_trip(sub: "sub-1", email: "x@example.com") }
    end
    assert_equal 1, tenant { Organizations::Identity.count }
  end

  test "a sub linked to someone else is refused and nothing moves" do
    other = tenant { Organizations::User.create!(first_name: "Bob", last_name: "B", email: "bob@example.com") }
    tenant { other.identities.create!(provider: "google_oauth2", uid: "sub-1") }

    round_trip(sub: "sub-1", email: "x@example.com")

    assert_equal "This Google account cannot be connected", flash[:alert]
    assert_equal [ other.id ], tenant { Organizations::Identity.pluck(:organizations_user_id) }
    assert_equal 1, rejections("sub_unavailable")
    assert_rejection_event "sub_unavailable"
  end

  test "refuses a different session, user, stale authentication, option off or replay" do
    token = connect_proof
    cookies.delete("session_token")
    sign_in_tenant
    assert_rejection(token, :other_session)

    token = connect_proof(user_id: tenant { user.id } + 1000)
    assert_rejection(token, :other_session)

    token = connect_proof
    tenant { Organizations::Session.update_all(authenticated_at: 20.minutes.ago) }
    assert_rejection(token, :not_recent)

    tenant { Organizations::Session.update_all(authenticated_at: Time.current) }
    token = connect_proof
    tenant { Organizations::Setting[:authentication].update(google_enabled: false) }
    assert_rejection(token, :unavailable)
    tenant { Organizations::Setting[:authentication].update(google_enabled: true) }

    token = connect_proof
    get_consumption(token)
    assert_equal "Google connected", flash[:notice]
    cookies[:google_connect_verifier] = @verifier_cookie
    assert_rejection(token, :replayed, identities: 1)
  end

  test "a sign-in proof never connects" do
    start_connect
    challenge = Authentication::Handoff.challenge_for(signed_cookie(:google_connect_verifier))
    login_proof = Authentication::Handoff.issue_google(purpose: "sign_in", slug: "acme", sub: "sub-1", email: platform_users(:one).email, email_verified: true, challenge:)

    assert_rejection(login_proof, :invalid_token)
  end

  test "refuses a missing verifier, another tenant and expiry" do
    token = connect_proof
    cookies.delete("google_connect_verifier")
    assert_rejection(token, :missing_verifier)

    other = Authentication::Handoff.issue_google(purpose: "connect", slug: "other", sub: "sub-1", challenge: connect_claims["challenge"], session_id: 1, user_id: 1)
    assert_rejection(other, :invalid_token)

    token = connect_proof
    travel 31.seconds
    assert_rejection(token, :expired)
  end

  test "a rate limited consumption drops a live verifier and goes back to Account with the toast" do
    with_rate_limit_cache do
      ip = { "REMOTE_ADDR" => "203.0.113.9" }
      10.times { get consume_tenant_account_google_path(token: "invalid"), headers: ip }
      token = connect_proof
      assert cookies[:google_connect_verifier].present?

      get consume_tenant_account_google_path(token:), headers: ip

      assert_redirected_to tenant_account_url(host: tenant_host, section: "account-security", anchor: "account-security")
      assert_equal I18n.t("flash.rate_limited"), flash[:alert]
      assert cookies[:google_connect_verifier].blank?
      assert_equal 0, tenant { Organizations::Identity.count }
      assert_equal "no-store", headers["Cache-Control"]
      assert_equal "no-referrer", headers["Referrer-Policy"]
    end
  end

  test "a provider failure in the connect flow ends in Account" do
    intent = start_connect
    OmniAuth.config.mock_auth[:google_oauth2] = :access_denied
    host! "conectar.localhost"

    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    follow_redirect!

    assert_match %r{\Ahttp://acme\.conectar\.localhost/account/google/consume\z}, response.location
    host! tenant_host
    get response.location
    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-security", anchor: "account-security")
    assert_equal 0, tenant { Organizations::Identity.count }
  end

  test "disconnect removes the link and ends the other sessions" do
    identity = tenant { user.identities.create!(provider: "google_oauth2", uid: "sub-1") }
    other = tenant { user.sessions.create! }

    assert_difference -> { tenant { Organizations::Identity.count } }, -1 do
      delete tenant_account_identity_url(identity, host: tenant_host)
    end

    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-security", anchor: "account-security")
    assert_equal "Google disconnected", flash[:notice]
    assert_not tenant { Organizations::Session.exists?(other.id) }
    assert_equal 1, tenant { user.sessions.count }
  end

  test "disconnect needs a recent authentication" do
    identity = tenant { user.identities.create!(provider: "google_oauth2", uid: "sub-1") }
    tenant { Organizations::Session.update_all(authenticated_at: 20.minutes.ago) }

    assert_no_difference -> { tenant { Organizations::Identity.count } } do
      delete tenant_account_identity_url(identity, host: tenant_host)
    end

    assert_redirected_to new_tenant_account_reauthentication_url(host: tenant_host, return_to: tenant_account_path(section: "account-security", anchor: "account-security"), reason: :disconnect_google)
  end

  test "disconnect refuses the last way in and only touches the user's own identity" do
    tenant { user.update_columns(password_digest: nil) }
    identity = tenant { user.identities.create!(provider: "google_oauth2", uid: "sub-1") }
    other = tenant { Organizations::User.create!(first_name: "Bob", last_name: "B", email: "bob@example.com") }
    foreign = tenant { other.identities.create!(provider: "google_oauth2", uid: "sub-2") }
    extra = tenant { user.sessions.create! }

    with_mail_unconfigured { delete tenant_account_identity_url(identity, host: tenant_host) }
    assert_equal "Set a password or verify your email before disconnecting Google", flash[:alert]
    assert_equal 2, tenant { Organizations::Identity.count }
    assert tenant { Organizations::Session.exists?(extra.id) }

    delete tenant_account_identity_url(foreign, host: tenant_host)
    assert_response :not_found
    assert_equal 2, tenant { Organizations::Identity.count }
  end

  private

  def tenant(&) = Tenancy::Record.with_tenant("acme", &)
  def tenant_host = "acme.conectar.localhost"
  def user = Organizations::User.find_by!(email: platform_users(:one).email)

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def start_connect
    host! tenant_host
    post tenant_account_google_url(host: tenant_host)
    @verifier_cookie = cookies[:google_connect_verifier]
    Rack::Utils.parse_query(URI.parse(response.location).query).fetch("intent")
  end

  def connect_claims = Authentication::Handoff.verify_intent(start_connect)

  def connect_proof(user_id: nil)
    claims = connect_claims
    Authentication::Handoff.issue_google(purpose: "connect", slug: "acme", sub: "sub-1", challenge: claims["challenge"],
      session_id: claims["session_id"], user_id: user_id || claims["user_id"])
  end

  def signed_cookie(name)
    ActionDispatch::TestRequest.create.cookie_jar.tap { |jar| jar[name] = cookies[name] }.signed[name]
  end

  # The whole trip: tenant, apex entry, OAuth (simulated), apex callback, then the tenant's consumption.
  def round_trip(sub:, email:, email_verified: true)
    intent = start_connect
    mock_google(sub:, email:, email_verified:)
    host! "conectar.localhost"
    get identity_entry_path("google_oauth2", intent:)
    post "/auth/google_oauth2?#{{ intent: }.to_query}"
    follow_redirect!
    assert_response :redirect
    host! tenant_host
    get response.location
  end

  def get_consumption(token)
    host! tenant_host
    get consume_tenant_account_google_path(token:)
  end

  def rejections(reason)
    tenant { Organizations::AuditEvent.where(action: "session.google_connect_rejected").select { |event| event.metadata["reason"] == reason }.size }
  end

  def assert_rejection(token, reason, identities: 0)
    get_consumption(token)

    assert_redirected_to tenant_account_url(host: tenant_host, section: "account-security", anchor: "account-security")
    assert cookies[:google_connect_verifier].blank?
    assert_equal "no-store", headers["Cache-Control"]
    assert_operator rejections(reason.to_s), :>=, 1
    assert_equal identities, tenant { Organizations::Identity.count }
    assert_equal "no-referrer", headers["Referrer-Policy"]
    assert_equal I18n.t("flash.identity_failed"), flash[:alert]
    assert_rejection_event reason.to_s
  end

  # The refusal is recorded with only its reason, and the signed-in user as the actor.
  def assert_rejection_event(reason)
    event = tenant { Organizations::AuditEvent.where(action: "session.google_connect_rejected").last }
    assert_equal [ "failure", { "reason" => reason } ], [ event.outcome, event.metadata ]
    assert_equal [ "Organizations::User", tenant { user.id } ], [ event.actor_type, event.actor_id ]
  end
end
