module Mailer
  DEVELOPMENT_FROM = "conectar <no-reply@conectar.localhost>"

  def self.from
    if Rails.env.production?
      smtp[:from].presence
    else
      DEVELOPMENT_FROM
    end
  end

  # Em produção o envio só existe com SMTP e remetente em credentials.
  def self.configured?
    return true unless Rails.env.production?

    smtp[:address].present? && smtp[:from].present?
  end

  def self.smtp
    Rails.application.credentials.smtp || {}
  end
  private_class_method :smtp
end
