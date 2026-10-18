class MailDeliveryJob < ActionMailer::MailDeliveryJob
  EMAIL = /[^\s<>"',;]+@[^\s<>"',;]+/

  # Arguments may carry a one-time code; Active Job would print them when enqueuing and running.
  self.log_arguments = false

  rescue_from StandardError, with: :log_and_handle_failure

  private
  # Sem destinatário nem corpo: a mensagem do SMTP pode citar o endereço.
  def log_and_handle_failure(exception)
    mailer, action = arguments
    detail = exception.message.gsub(EMAIL, "[email]")
    Rails.logger.error("[mail] delivery failed mailer=#{mailer} action=#{action} error=#{exception.class}: #{detail}")
    handle_exception_with_mailer_class(exception)
  end
end
