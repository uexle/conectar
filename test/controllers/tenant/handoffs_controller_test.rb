require "test_helper"

class Tenant::HandoffsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    @creator = platform_users(:one).verify_email!
    provision_organization(@creator, "acme")
    @portal_session = @creator.sessions.create!
    host! "acme.conectar.localhost"
  end

  teardown { destroy_tenant "acme" }

  test "starts from a ready tenant with a signed host-only verifier and only the callback parameters" do
    freeze_time do
      challenge = start_handoff
      uri = URI.parse(response.location)
      cookie = Array(headers["Set-Cookie"]).join("\n")

      assert_equal [ "conectar.localhost", portal_handoff_path ], [ uri.host, uri.path ]
      assert_equal %w[ challenge intent_token slug ], URI.decode_www_form(uri.query).map(&:first).sort
      assert_match(Authentication::Handoff::CHALLENGE_FORMAT, challenge)
      assert_match(/handoff_verifier=.*; path=\/; expires=#{Regexp.escape(10.minutes.from_now.httpdate)}; httponly; samesite=lax/i, cookie)
      assert_no_match(/domain=/i, cookie)
      assert_no_match(/secure/i, cookie.split(";").drop(1).join(";"))
      assert_equal "no-store", headers["Cache-Control"]
      assert_equal "no-referrer", headers["Referrer-Policy"]
      assert_equal "http://conectar.localhost/handoff/issue?challenge=[FILTERED]&intent_token=[FILTERED]&slug=acme", response.filtered_location

      first_cookie = cookies[:handoff_verifier]
      assert_not_equal challenge, start_handoff
      assert_not_equal first_cookie, cookies[:handoff_verifier]
    end
  end

  test "does not set or replace a verifier without a live start token for this tenant" do
    get new_tenant_handoff_path
    assert_response :not_found
    assert_nil cookies[:handoff_verifier]

    get new_tenant_handoff_path(start_token: start_token(slug: "other"))
    assert_response :not_found
    assert_nil cookies[:handoff_verifier]

    used_token = start_token
    start_handoff(used_token)
    first_cookie = cookies[:handoff_verifier]
    get new_tenant_handoff_path(start_token: used_token)
    assert_response :not_found
    assert_equal first_cookie, cookies[:handoff_verifier]
  end

  test "consumes once through the session lifecycle and logs only the sign-in method" do
    challenge = start_handoff
    original_cookie = cookies[:handoff_verifier]
    token = issue(challenge)

    assert_difference -> { tenant { Organizations::Session.count } }, 1 do
      get consume_tenant_handoff_path(token:)
    end
    assert_redirected_to tenant_root_path
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
    assert cookies[:handoff_verifier].blank?
    assert_equal "#{consume_tenant_handoff_path}?token=[FILTERED]", request.filtered_path
    assert cookies[:session_token]
    assert_no_match(/domain=/i, Array(headers["Set-Cookie"]).join("\n"))
    tenant do
      session = Organizations::Session.last
      assert_equal @creator.email, session.organizations_user.email
      refute session.recently_authenticated?
      refute session.expired?
      assert_equal({ "method" => "handoff" }, Organizations::AuditEvent.find_by!(action: "session.signed_in").metadata)
    end

    cookies.delete("session_token")
    cookies[:handoff_verifier] = original_cookie
    assert_rejection(token, :replayed, spent: 0)
  end

  test "rejects missing and changed browser cookies without consuming the jti" do
    token = issue(start_handoff)
    cookies.delete("handoff_verifier")
    assert_rejection(token, :missing_verifier)

    start_handoff
    assert_rejection(token, :wrong_browser)

    start_handoff
    cookies[:handoff_verifier] = "unsigned"
    assert_rejection(token, :missing_verifier)
  end

  test "verifier expires after ten minutes even with a fresh token" do
    challenge = start_handoff
    expired_cookie = cookies[:handoff_verifier]
    travel 10.minutes + 1.second
    cookies[:handoff_verifier] = expired_cookie

    assert_rejection(issue(challenge), :missing_verifier)
  end

  test "rejects expired, wrong-tenant, altered and wrong-purpose tokens alike" do
    challenge = start_handoff
    assert_rejection(issue(challenge, slug: "other"), :wrong_tenant)

    challenge = start_handoff
    token = issue(challenge)
    travel 31.seconds
    assert_rejection(token, :expired)

    challenge = start_handoff
    token = issue(challenge)
    changed = token.dup
    changed[0] = changed[0] == "a" ? "b" : "a"
    assert_rejection(changed, :invalid_token)

    challenge = start_handoff
    wrong_purpose = Authentication::Handoff.send(:encryptor).encrypt_and_sign({ challenge: }, purpose: "wrong")
    assert_rejection(wrong_purpose, :invalid_token)
  end

  test "consumes the jti before refusing a missing or unverified tenant user" do
    challenge = start_handoff
    original_cookie = cookies[:handoff_verifier]
    missing = issue(challenge, email: "missing@example.com")
    assert_rejection(missing, :unknown_user, spent: 1)

    cookies[:handoff_verifier] = original_cookie
    assert_rejection(missing, :replayed)

    tenant { Organizations::User.find_by!(email: @creator.email).update!(email_verified_at: nil) }
    assert_rejection(issue(start_handoff), :unverified_email, spent: 1)
    assert_equal 1, tenant { Organizations::User.count }

    follow_redirect!
    assert_select "[role=alert]", "Incorrect email or password."
  end

  test "consumption limits requests per IP and deletes the verifier even when rate limited" do
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ip = { "REMOTE_ADDR" => "203.0.113.5" }
    10.times { get consume_tenant_handoff_path(token: "invalid"), headers: ip }
    token = issue(start_handoff)

    assert_no_difference -> { tenant { Organizations::HandoffConsumption.count } } do
      get consume_tenant_handoff_path(token:), headers: ip
    end
    assert_redirected_to tenant_login_path
    assert_equal I18n.t("flash.rate_limited"), flash[:alert]
    assert cookies[:handoff_verifier].blank?
    follow_redirect!
    assert_select "[role=alert]", /try again/i

    token = issue(start_handoff)
    get consume_tenant_handoff_path(token:), headers: { "REMOTE_ADDR" => "203.0.113.6" }
    assert_redirected_to tenant_root_path
  ensure
    Rails.cache = previous_cache
  end

  private

  def start_handoff(token = start_token)
    get new_tenant_handoff_path(start_token: token)
    assert_response :found
    URI.decode_www_form(URI.parse(response.location).query).to_h.fetch("challenge")
  end

  def start_token(slug: "acme")
    Platform::HandoffIntent.start(session: @portal_session, slug:)
  end

  def issue(challenge, slug: "acme", email: @creator.email)
    Authentication::Handoff.issue(slug:, email:, challenge:)
  end

  def tenant(&block)
    Tenancy::Record.with_tenant("acme", &block)
  end

  def assert_rejection(token, reason, spent: 0)
    operations = []
    compared_operations = [ "Claim handoff", "Organizations::User Load", "Organizations::AuditEvent Create" ]
    subscriber = ->(_name, _start, _finish, _id, payload) do
      operations << payload[:name] if compared_operations.include?(payload[:name])
    end
    assert_difference -> { tenant { Organizations::HandoffConsumption.count } }, spent do
      assert_no_difference -> { tenant { Organizations::Session.count } } do
        ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") { get consume_tenant_handoff_path(token:) }
      end
    end

    assert_equal compared_operations, operations
    assert_redirected_to tenant_login_path
    assert_equal "invalid_credentials", flash[:auth_error]
    assert_nil cookies[:session_token]
    assert cookies[:handoff_verifier].blank?
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
    event = tenant { Organizations::AuditEvent.where(action: "session.handoff_rejected").last }
    assert_equal "failure", event.outcome
    assert_equal({ "reason" => reason.to_s }, event.metadata)
    assert_equal [ nil, nil, "system" ], [ event.actor_type, event.actor_id, event.actor_label ]
  end
end
