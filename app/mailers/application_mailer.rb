class ApplicationMailer < ActionMailer::Base
  self.delivery_job = MailDeliveryJob

  default from: -> { ::Mailer.from }
  layout "mailer"
end
