module MailTestHelper
  def with_mail_unconfigured
    original = ApplicationMailer.method(:configured?)
    ApplicationMailer.define_singleton_method(:configured?) { false }
    yield
  ensure
    ApplicationMailer.define_singleton_method(:configured?, original)
  end

  # The 6-digit code of the last delivered mail (the only place it ever appears).
  def delivered_code
    ActionMailer::Base.deliveries.last.text_part.body.to_s[/\b\d{6}\b/]
  end

  # Makes the next codes deterministic (the CSPRNG draw) so a test never depends on a collision.
  def with_fixed_code(number)
    original = SecureRandom.method(:random_number)
    SecureRandom.define_singleton_method(:random_number) { |*| number }
    yield
  ensure
    SecureRandom.define_singleton_method(:random_number, original)
  end

  def capture_debug_logs
    io = StringIO.new
    logger = ActiveSupport::Logger.new(io)
    loggers = [ Rails, ActionMailer::Base, ActiveJob::Base, ActiveRecord::Base ]
    previous = loggers.map(&:logger)
    loggers.each { |target| target.logger = logger }
    yield
    io.string
  ensure
    loggers.zip(previous) { |target, old| target.logger = old }
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include MailTestHelper
end
