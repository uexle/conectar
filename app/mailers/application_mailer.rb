class ApplicationMailer < ActionMailer::Base
  DEVELOPMENT_FROM = "conectar <no-reply@conectar.localhost>"

  self.delivery_job = MailDeliveryJob

  default from: -> { ApplicationMailer.sender }
  layout "mailer"

  class << self
    def sender
      if Rails.env.production?
        smtp_credentials[:from].presence
      else
        DEVELOPMENT_FROM
      end
    end

    # Em produção o envio só existe com SMTP e remetente em credentials.
    def configured?
      return true unless Rails.env.production?

      smtp_credentials[:address].present? && smtp_credentials[:from].present?
    end

    private
    def smtp_credentials = Rails.application.credentials.smtp || {}
  end
end
