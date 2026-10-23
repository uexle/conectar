# At debug level ActionMailer would print the whole message, body included, and one-time codes
# travel in the body. Keep the info line ("Delivered mail ...") and drop the debug ones.
ActiveSupport.on_load(:action_mailer) do
  require "action_mailer/log_subscriber"
  ActionMailer::LogSubscriber.prepend(Module.new { def debug(*) = nil })
end
