Rails.application.config.after_initialize do
  LogContext::Formatter.install(Rails.logger)
  Rails.error.subscribe(LogContext::ErrorSubscriber.new)
  ActiveSupport.on_load(:active_job) { include LogContext::Job }
end
