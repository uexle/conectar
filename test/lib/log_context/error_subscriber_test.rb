require "test_helper"

class LogContext::ErrorSubscriberTest < ActiveSupport::TestCase
  setup do
    @io = StringIO.new
    @previous = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(@io)
  end

  teardown { Rails.logger = @previous }

  test "writes one key value line with the context" do
    report(StandardError.new("boom"), handled: false, severity: :error, source: "application.active_job", context: { job: "SomeJob" })

    line = @io.string.lines.first
    assert_match(/\A\[error\] class="StandardError" handled="false" severity="error" source="application.active_job" message="boom" job="SomeJob"( tenant="[^"]*")?$/, line)
  end

  test "masks emails and filters secrets in the context" do
    report(StandardError.new("550 rejected ana@example.com"), handled: true, severity: :warning, context: { password: "hunter2", tenant: "acme" })

    assert_includes @io.string, 'message="550 rejected [email]"'
    assert_includes @io.string, 'password="[FILTERED]"'
    assert_includes @io.string, 'tenant="acme"'
    assert_no_match(/ana@example\.com|hunter2/, @io.string)
  end

  test "keeps a long multi line message on one short line" do
    report(StandardError.new("a\nb " * 400), handled: true, severity: :error)

    line = @io.string.lines.first
    assert_equal 1, @io.string.lines.count { |entry| entry.start_with?("[error] class") }
    assert_operator line.length, :<, 500
  end

  test "backtrace goes to a separate debug line with a few frames" do
    error = StandardError.new("boom")
    error.set_backtrace(Array.new(20) { |index| "#{Rails.root}/app/models/thing.rb:#{index}:in 'call'" })

    report(error, handled: true, severity: :error)

    trace = @io.string.lines.find { |entry| entry.start_with?("[error] backtrace=") }
    assert_equal 5, trace.split(" | ").size
  end

  test "never raises, even when the logger does" do
    Rails.logger = Object.new.tap { |logger| logger.define_singleton_method(:error) { |*| raise "disk full" } }

    assert_nothing_raised { report(StandardError.new("boom"), handled: false, severity: :error) }
  end

  test "is subscribed to Rails.error" do
    Rails.error.report(StandardError.new("through the reporter"), handled: true)

    assert_includes @io.string, "through the reporter"
  end

  private
  def report(error, handled:, severity:, source: nil, context: {})
    LogContext::ErrorSubscriber.new.report(error, handled:, severity:, source:, context:)
  end
end
