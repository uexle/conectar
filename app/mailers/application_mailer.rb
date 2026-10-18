class ApplicationMailer < ActionMailer::Base
  self.delivery_job = MailDeliveryJob

  default from: -> { ::Mailer.from }
  layout "mailer"

  around_deliver :record_delivery

  private
  # Records the outcome and re-raises: MailDeliveryJob keeps logging the failure.
  def record_delivery
    yield
    save_delivery("sent")
  rescue StandardError => error
    save_delivery("failed", error)
    raise error
  end

  # Where the row goes follows the tenant of the delivery, never a global.
  def save_delivery(status, error = nil)
    delivery_model.create!(
      mailer: "#{self.class.name}##{action_name}",
      subject: message.subject.to_s,
      to_address: Array(message.to).join(", "),
      status:,
      error_class: error&.class&.name,
      error_message: error&.message,
      message_id: message.message_id,
      request_id: Current.request_id
    )
  rescue StandardError => failure
    # A failed write must neither stop the delivery nor hide the original error.
    Rails.error.report(failure, handled: true, context: { mailer: self.class.name, action: action_name })
  end

  def delivery_model
    Tenancy::Record.current_tenant ? Organizations::MailDelivery : Platform::MailDelivery
  end
end
