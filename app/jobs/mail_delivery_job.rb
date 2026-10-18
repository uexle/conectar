class MailDeliveryJob < ActionMailer::MailDeliveryJob
  EMAIL = /[^\s<>"',;]+@[^\s<>"',;]+/

  rescue_from StandardError, with: :log_and_handle_failure

  before_perform { Current.request_id = @request_id if @request_id }

  # The delivery record keeps the request that enqueued the mail.
  def serialize
    super.merge("request_id" => Current.request_id)
  end

  def deserialize(job_data)
    super
    @request_id = job_data["request_id"]
  end

  private
  # Sem destinatário nem corpo: a mensagem do SMTP pode citar o endereço.
  def log_and_handle_failure(exception)
    mailer, action = arguments
    detail = exception.message.gsub(EMAIL, "[email]")
    Rails.logger.error("[mail] delivery failed mailer=#{mailer} action=#{action} error=#{exception.class}: #{detail}")
    handle_exception_with_mailer_class(exception)
  end
end
