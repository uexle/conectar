# The email of the account and the proof that its owner holds the mailbox (a one-time code).
# Needs the `email_codes` association and the `email_verified_at` column of the including user.
module Authentication::EmailVerifiable
  extend ActiveSupport::Concern

  # One address only: no comma, semicolon, space or line break. The email is mailed as typed
  # (codes), so a list would relay the mail to every recipient.
  EMAIL_FORMAT = URI::MailTo::EMAIL_REGEXP

  included do
    validates :email, format: { with: EMAIL_FORMAT }, allow_blank: true, if: :email_changed?
  end

  def email_verified?
    email_verified_at.present?
  end

  # Read-only value for the Formable record view (translated in listings.catalogs).
  def email_status
    email_verified? ? "verified" : "unverified"
  end

  def verify_email!(at: Time.current)
    update!(email_verified_at: at) unless email_verified?
    self
  end

  def issue_email_code(purpose:, ip_address: nil, nonce: nil)
    email_codes.klass.issue(self, purpose:, ip_address:, nonce:)
  end

  def verify_email_code(purpose:, code:)
    email_codes.klass.verify(self, purpose:, code:)
  end

  # Idempotent: an already verified email passes without touching the code.
  def verify_email_with_code(code)
    return true if email_verified?
    return false unless verify_email_code(purpose: :verify_email, code:)

    verify_email!
    true
  end

  # Entering with the code proves the mailbox: the email gets verified and the password, if any, stays.
  def sign_in_with_email_code(code, nonce:)
    return false unless email_codes.klass.verify(self, purpose: :sign_in, code:, nonce:)

    verify_email!
    true
  end
end
