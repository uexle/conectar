require "test_helper"

class LogContext::FormatterTest < ActiveSupport::TestCase
  Session = Struct.new(:platform_user_id)
  ApiUser = Class.new do
    def self.name = "Organizations::User"
    def id = 7
    def email = "api@example.com"
  end

  teardown { Current.reset }

  test "the actor is an id, never an email or a name" do
    assert_nil LogContext::Formatter.actor

    Current.session = Session.new(platform_users(:one).id)
    assert_equal "platform_user:#{platform_users(:one).id}", LogContext::Formatter.actor

    Current.reset
    Current.api_user = ApiUser.new
    assert_equal "organizations_user:7", LogContext::Formatter.actor
  end

  test "adds the actor once it is known and leaves the other lines alone" do
    io = StringIO.new
    logger = ActiveSupport::TaggedLogging.logger(io)
    LogContext::Formatter.install(logger)
    LogContext::Formatter.install(logger)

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

  test "never breaks the line when the actor cannot be resolved" do
    io = StringIO.new
    logger = ActiveSupport::TaggedLogging.logger(io)
    LogContext::Formatter.install(logger)
    Current.session = Object.new.tap { |session| session.define_singleton_method(:try) { |*| raise "boom" } }

    logger.info("still logged")

    assert_includes io.string, "still logged"
  end
end
