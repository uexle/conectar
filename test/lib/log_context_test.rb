require "test_helper"

class LogContextTest < ActiveSupport::TestCase
  Session = Struct.new(:platform_user_id)
  ApiUser = Class.new do
    def self.name = "Organizations::User"
    def id = 7
    def email = "api@example.com"
  end

  teardown { Current.reset }

  test "names the surface and the tenant from the host" do
    {
      "conectar.localhost" => [ "surface=portal", nil ],
      "admin.conectar.localhost" => [ "surface=admin", nil ],
      "acme.conectar.localhost" => [ "surface=tenant", "tenant=acme" ]
    }.each do |host, (surface, tenant)|
      request = ActionDispatch::TestRequest.create("HTTP_HOST" => host, "PATH_INFO" => "/")

      assert_equal surface, LogContext.surface_tag(request), host
      tenant ? assert_equal(tenant, LogContext.tenant_tag(request), host) : assert_nil(LogContext.tenant_tag(request), host)
    end
  end

  test "the tenant API is its own surface and keeps the tenant" do
    request = ActionDispatch::TestRequest.create("HTTP_HOST" => "acme.conectar.localhost", "PATH_INFO" => "/api/projects")

    assert_equal "surface=api", LogContext.surface_tag(request)
    assert_equal "tenant=acme", LogContext.tenant_tag(request)
  end

  test "the actor is an id, never an email or a name" do
    assert_nil LogContext.actor

    Current.session = Session.new(platform_users(:one).id)
    assert_equal "platform_user:#{platform_users(:one).id}", LogContext.actor

    Current.reset
    Current.api_user = ApiUser.new
    assert_equal "organizations_user:7", LogContext.actor
  end

  test "request tags are configured for every environment" do
    assert_equal 3, Rails.application.config.log_tags.size
  end

  test "the formatter adds the actor once it is known and leaves the other lines alone" do
    io = StringIO.new
    logger = ActiveSupport::TaggedLogging.logger(io)
    LogContext.install(logger)
    LogContext.install(logger)

    logger.tagged("rid") do
      logger.info("before")
      Current.api_user = ApiUser.new
      logger.info("after")
    end

    lines = io.string.lines
    assert_match(/\A\[rid\] before$/, lines.first)
    assert_match(/\A\[rid\] \[actor=organizations_user:7\] after$/, lines.last)
    assert_equal 1, lines.last.scan("actor=").size
    assert_no_match "api@example.com", io.string
  end

  test "filters context keys that look like secrets" do
    filtered = LogContext.filter(password: "x", token: "t", job: "Foo")

    assert_equal "[FILTERED]", filtered[:password]
    assert_equal "[FILTERED]", filtered[:token]
    assert_equal "Foo", filtered[:job]
  end
end
