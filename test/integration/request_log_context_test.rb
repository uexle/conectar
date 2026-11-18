require "test_helper"

class RequestLogContextTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    @io = StringIO.new
    @previous = ActionController::Base.logger
    ActionController::Base.logger = ActiveSupport::TaggedLogging.logger(@io).tap { |logger| LogContext::Formatter.install(logger) }
  end

  teardown do
    ActionController::Base.logger = @previous
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "a signed in tenant request logs the actor id and never the email" do
    host! "acme.conectar.localhost"
    post tenant_login_url(host: "acme.conectar.localhost"), params: { email: platform_users(:one).email, password: "password" }
    @io.truncate(0)
    @io.rewind

    get tenant_root_url(host: "acme.conectar.localhost")

    user_id = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email).id }
    assert_match(/\[actor=organizations_user:#{user_id}\] Completed 200/, @io.string)
    assert_no_match(/#{Regexp.escape(platform_users(:one).email)}/, @io.string)
  end

  test "every request line carries the request id, the surface and the tenant" do
    rack_io = StringIO.new
    previous = Rails.logger
    Rails.logger = ActiveSupport::TaggedLogging.logger(rack_io)

    get tenant_root_url(host: "acme.conectar.localhost")
    get dashboard_url(host: "conectar.localhost")

    assert_match(/\[[0-9a-f-]{36}\] \[surface=tenant\] \[tenant=acme\] Started GET "\/"/, rack_io.string)
    assert_match(/\[[0-9a-f-]{36}\] \[surface=portal\] Started GET "\/dashboard"/, rack_io.string)
    assert_no_match(/surface=portal\] \[tenant=/, rack_io.string)
  ensure
    Rails.logger = previous
  end

  test "an anonymous request has no actor" do
    host! "acme.conectar.localhost"

    get tenant_root_url(host: "acme.conectar.localhost")

    assert_includes @io.string, "Completed 302"
    assert_no_match(/actor=/, @io.string)
  end

  test "the staff surface logs the platform user id" do
    host! "admin.conectar.localhost"
    sign_in_as platform_users(:staff)
    @io.truncate(0)
    @io.rewind

    get staff_root_url(host: "admin.conectar.localhost")

    assert_match(/\[actor=platform_user:#{platform_users(:staff).id}\] Completed 200/, @io.string)
  end
end
