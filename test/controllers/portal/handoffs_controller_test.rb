require "test_helper"

class Portal::HandoffsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @creator = platform_users(:one).verify_email!
    @organization = Platform::Organization.register(platform_user: @creator, name: "Acme", slug: "acme")
    @organization.update_columns(status: "success")
    @verifier = SecureRandom.hex(32)
    @params = { slug: "acme", challenge: Tenancy::Handoff.challenge_for(@verifier) }
  end

  test "the verified creator issues one protected redirect without recent authentication" do
    host! "conectar.localhost:3443"
    sign_in_as @creator
    Current.session.update!(authenticated_at: 1.hour.ago)

    assert_difference -> { Platform::AuditEvent.where(action: "session.handoff_issued").count }, 1 do
      get portal_handoff_path, params: @params.merge(
        return_to: "https://example.com", host: "example.com", protocol: "http", port: 8080, token: "injected"
      )
    end

    assert_response :found
    uri = URI.parse(response.location)
    assert_equal [ "acme.conectar.localhost", 3443, consume_tenant_handoff_path ], [ uri.host, uri.port, uri.path ]
    query = URI.decode_www_form(uri.query)
    assert_equal [ "token" ], query.map(&:first)
    claims, reason = Tenancy::Handoff.verify(query.first.last, slug: "acme", verifier: @verifier)
    assert_nil reason
    assert_equal @creator.email, claims.fetch("email")
    assert_equal "no-referrer", headers["Referrer-Policy"]
    assert_equal "no-store", headers["Cache-Control"]
    assert_equal "http://acme.conectar.localhost:3443/handoff/consume?token=[FILTERED]", response.filtered_location
    assert_equal @organization.id, Platform::AuditEvent.find_by!(action: "session.handoff_issued").organization_id
    assert_nil Platform::AuditEvent.find_by!(action: "session.handoff_issued").metadata
  end

  test "without a session the normal login returns to the internal issue route" do
    get portal_handoff_path, params: @params.merge(return_to: "https://example.com")

    assert_redirected_to login_path
    assert_equal "no-store", headers["Cache-Control"]
    post login_path, params: { email: @creator.email, password: "password" }
    assert_redirected_to portal_handoff_path(**@params)

    follow_redirect!
    assert_match(%r{\Ahttp://acme\.conectar\.localhost/handoff/consume\?token=}, response.location)
  end

  test "a non-creator and an unknown slug receive the same opaque 404" do
    sign_in_as platform_users(:two).verify_email!

    get portal_handoff_path, params: @params
    assert_response :not_found
    first_body = response.body
    assert_equal @organization.id, Platform::AuditEvent.where(action: "session.handoff_denied").last.organization_id

    get portal_handoff_path, params: @params.merge(slug: "unknown")
    assert_response :not_found
    assert_equal first_body, response.body
    assert_nil Platform::AuditEvent.where(action: "session.handoff_denied").last.organization_id
  end

  test "a reserved host never receives a proof even if a registry row exists" do
    @organization.update_columns(slug: "admin")
    sign_in_as @creator

    get portal_handoff_path, params: @params.merge(slug: "admin")

    assert_response :not_found
    assert_nil response.location
    assert_not Platform::AuditEvent.exists?(action: "session.handoff_issued")
  end

  test "unverified creators, non-ready environments and malformed challenges are denied" do
    sign_in_as @creator
    @creator.update!(email_verified_at: nil)
    get portal_handoff_path, params: @params
    assert_response :not_found

    @creator.verify_email!
    @organization.update_columns(status: "processing")
    get portal_handoff_path, params: @params
    assert_response :not_found

    @organization.update_columns(status: "success")
    get portal_handoff_path, params: @params.merge(challenge: [ "invalid" ])
    assert_response :not_found
    assert_equal 3, Platform::AuditEvent.where(action: "session.handoff_denied", organization_id: @organization.id).count
    assert_not Platform::AuditEvent.exists?(action: "session.handoff_issued")
  end

  test "issue limits requests per IP before emitting another token" do
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    sign_in_as @creator
    ip = { "REMOTE_ADDR" => "203.0.113.5" }

    10.times do
      get portal_handoff_path, params: @params, headers: ip
      assert_match(%r{/handoff/consume\?token=}, response.location)
    end
    assert_no_difference -> { Platform::AuditEvent.where(action: "session.handoff_issued").count } do
      get portal_handoff_path, params: @params, headers: ip
    end
    assert_redirected_to dashboard_path

    get portal_handoff_path, params: @params, headers: { "REMOTE_ADDR" => "203.0.113.6" }
    assert_match(%r{/handoff/consume\?token=}, response.location)
  ensure
    Rails.cache = previous_cache
  end
end
