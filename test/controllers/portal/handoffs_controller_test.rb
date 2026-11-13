require "test_helper"

class Portal::HandoffsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @creator = platform_users(:one).verify_email!
    @organization = Platform::Organization.register(platform_user: @creator, name: "Acme", slug: "acme")
    @organization.update_columns(status: "success")
    @verifier = SecureRandom.hex(32)
    @challenge = Authentication::Handoff.challenge_for(@verifier)
  end

  test "a direct GET with a challenge cannot issue a handoff" do
    sign_in_as @creator

    get "/handoff/issue", params: { slug: "acme", challenge: @challenge }

    assert_equal 404, response.status
    assert_not Platform::AuditEvent.exists?(action: "session.handoff_issued")
  end

  test "only the CSRF-protected form submission creates a handoff intent" do
    original_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    sign_in_as @creator
    path = start_portal_handoff_path(slug: "acme")

    assert_no_difference "Platform::HandoffIntent.count" do
      get path
      assert_response :not_found

      post path, headers: { "Origin" => "https://unrelated.example" }
      assert_response 422

      post path, headers: { "Origin" => "http://conectar.localhost" }
      assert_response 422
    end

    get dashboard_path
    form = css_select("form[action='#{path}'][method=post][target=_blank]").sole
    token = form.at_css("input[name=authenticity_token]")["value"]
    assert_no_difference "Platform::HandoffIntent.count" do
      post path, params: { authenticity_token: token }, headers: { "Origin" => "http://other.conectar.localhost" }
      assert_response 422
    end

    assert_difference "Platform::HandoffIntent.count", 1 do
      post path, params: { authenticity_token: token }, headers: { "Origin" => "http://conectar.localhost" }
    end
    assert_response :see_other
    assert_equal @creator.sessions.sole.id, Platform::HandoffIntent.sole.platform_session_id
    assert_equal "acme", Platform::HandoffIntent.sole.slug
    assert_equal "http://acme.conectar.localhost/handoff/new?start_token=[FILTERED]", response.filtered_location
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "no-referrer", headers["Referrer-Policy"]
  ensure
    ActionController::Base.allow_forgery_protection = original_protection
  end

  test "the verified creator issues one protected redirect without recent authentication" do
    host! "conectar.localhost:3443"
    sign_in_as @creator
    Current.session.update!(authenticated_at: 1.hour.ago)
    params = bound_intent

    assert_difference -> { Platform::AuditEvent.where(action: "session.handoff_issued").count }, 1 do
      get portal_handoff_path, params: params.merge(
        return_to: "https://example.com", host: "example.com", protocol: "http", port: 8080, token: "injected"
      )
    end

    assert_response :found
    uri = URI.parse(response.location)
    assert_equal [ "acme.conectar.localhost", 3443, consume_tenant_handoff_path ], [ uri.host, uri.port, uri.path ]
    query = URI.decode_www_form(uri.query)
    assert_equal [ "token" ], query.map(&:first)
    claims, reason = Authentication::Handoff.verify(query.first.last, slug: "acme", verifier: @verifier)
    assert_nil reason
    assert_equal @creator.email, claims.fetch("email")
    assert_equal "no-referrer", headers["Referrer-Policy"]
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "http://acme.conectar.localhost:3443/handoff/consume?token=[FILTERED]", response.filtered_location
    assert_equal @organization.id, Platform::AuditEvent.find_by!(action: "session.handoff_issued").organization_id
    assert_nil Platform::AuditEvent.find_by!(action: "session.handoff_issued").metadata

    get portal_handoff_path, params: params
    assert_response :not_found
    assert_equal 1, Platform::AuditEvent.where(action: "session.handoff_issued").count
  end

  test "without the original session login returns to the dashboard without carrying a handoff" do
    post start_portal_handoff_path(slug: "acme"), params: { return_to: "https://example.com" }
    assert_redirected_to login_path
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal 0, Platform::HandoffIntent.count

    login_session = @creator.sessions.create!
    params = bound_intent(session: login_session)
    get portal_handoff_path, params: params
    assert_redirected_to login_path

    post login_path, params: { email: @creator.email, password: "password" }
    assert_redirected_to dashboard_path
    get portal_handoff_path, params: params
    assert_response :not_found
    assert_not Platform::AuditEvent.exists?(action: "session.handoff_issued")
  end

  test "a non-creator and an unknown slug receive the same opaque 404" do
    sign_in_as platform_users(:two).verify_email!

    post start_portal_handoff_path(slug: "acme")
    assert_response :not_found
    first_body = response.body
    assert_equal @organization.id, Platform::AuditEvent.where(action: "session.handoff_denied").last.organization_id

    post start_portal_handoff_path(slug: "unknown")
    assert_response :not_found
    assert_equal first_body, response.body
    assert_nil Platform::AuditEvent.where(action: "session.handoff_denied").last.organization_id
    assert_equal 0, Platform::HandoffIntent.count
  end

  test "a reserved host never receives a proof even if a registry row exists" do
    @organization.update_columns(slug: "admin")
    sign_in_as @creator

    post start_portal_handoff_path(slug: "admin")

    assert_response :not_found
    assert_nil response.location
    assert_equal 0, Platform::HandoffIntent.count
  end

  test "rechecks a verified creator and ready environment before issue" do
    sign_in_as @creator
    params = bound_intent
    @creator.update!(email_verified_at: nil)
    get portal_handoff_path, params: params
    assert_response :not_found

    @creator.verify_email!
    @organization.update_columns(status: "processing")
    get portal_handoff_path, params: params
    assert_response :not_found

    @organization.update_columns(status: "success")
    get portal_handoff_path, params: params.merge(challenge: [ @challenge ])
    assert_response :not_found
    assert_equal 3, Platform::AuditEvent.where(action: "session.handoff_denied", organization_id: @organization.id).count
    assert_not Platform::AuditEvent.exists?(action: "session.handoff_issued")
  end

  test "refuses a substituted challenge, a missing nonce, a wrong slug and an expired intent" do
    sign_in_as @creator
    other = Platform::Organization.register(platform_user: platform_users(:two), name: "Other", slug: "other")
    other.update_columns(status: "success")
    params = bound_intent

    get portal_handoff_path, params: params.merge(challenge: Authentication::Handoff.challenge_for("unrelated"))
    assert_response :not_found
    get portal_handoff_path, params: params.except(:intent_token)
    assert_response :not_found
    get portal_handoff_path, params: params.merge(slug: "other")
    assert_response :not_found

    travel Platform::HandoffIntent::TTL + 1.second
    get portal_handoff_path, params: params
    assert_response :not_found
    assert_not Platform::AuditEvent.exists?(action: "session.handoff_issued")
  end

  test "rate limits start and issue independently before allowing another handoff" do
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    sign_in_as @creator
    ip = { "REMOTE_ADDR" => "203.0.113.5" }
    path = start_portal_handoff_path(slug: "acme")

    10.times do
      post path, headers: ip
      assert_response :see_other
      assert_equal "acme.conectar.localhost", URI.parse(response.location).host
      start_token = URI.decode_www_form(URI.parse(response.location).query).to_h.fetch("start_token")
      intent_token = Platform::HandoffIntent.bind(start_token, slug: "acme", challenge: @challenge)
      get portal_handoff_path, params: { slug: "acme", challenge: @challenge, intent_token: }, headers: ip
      assert_equal consume_tenant_handoff_path, URI.parse(response.location).path
    end
    assert_no_difference "Platform::HandoffIntent.count" do
      post path, headers: ip
    end
    assert_redirected_to dashboard_path

    params = bound_intent
    assert_no_difference -> { Platform::AuditEvent.where(action: "session.handoff_issued").count } do
      get portal_handoff_path, params:, headers: ip
    end
    assert_redirected_to dashboard_path

    get portal_handoff_path, params:, headers: { "REMOTE_ADDR" => "203.0.113.6" }
    assert_equal consume_tenant_handoff_path, URI.parse(response.location).path
  ensure
    Rails.cache = previous_cache
  end

  private

  def bound_intent(session: Current.session)
    start_token = Platform::HandoffIntent.start(session:, slug: "acme")
    intent_token = Platform::HandoffIntent.bind(start_token, slug: "acme", challenge: @challenge)
    { slug: "acme", challenge: @challenge, intent_token: }
  end
end
