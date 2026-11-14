# Issues and sends a one-time code. The code is created here, inside perform, so it never
# travels as a job argument (solid_queue_jobs.arguments and failed_executions keep them).
# It takes the address, not a user: the request does the same work whether or not the
# account exists, which keeps the response (and its time) neutral. The tenant is captured by
# activerecord-tenanted when the job is enqueued from a tenant host.
#
# The staged sign_up account (names and password digest) is an argument too, so it travels sealed
# (seal_payload) and is only opened here: a seal for another address or persistence, tampered,
# expired or missing stages nothing.
class Authentication::EmailCodeJob < ApplicationJob
  PAYLOAD_KEY_SALT = "sign-up-payload:v1"
  PAYLOAD_CIPHER = "aes-256-gcm"

  # nonce and payload (sealed staged account) are not for the log either.
  self.log_arguments = false

  rescue_from StandardError, with: :log_failure

  class << self
    def seal_payload(user_class, email, payload)
      payload_encryptor.encrypt_and_sign(payload, purpose: payload_purpose(user_class, email),
        expires_in: Authentication::OneTimeCode::TTL)
    end

    def open_payload(user_class, email, sealed)
      return unless sealed.is_a?(String)

      payload = payload_encryptor.decrypt_and_verify(sealed, purpose: payload_purpose(user_class, email))
      payload if payload.is_a?(Hash)
    rescue ActiveSupport::MessageEncryptor::InvalidMessage
      nil
    end

    private
    def payload_purpose(user_class, email)
      "sign-up-payload:#{user_class.name}:#{email}"
    end

    def payload_encryptor
      key = Rails.application.key_generator.generate_key(PAYLOAD_KEY_SALT, ActiveSupport::MessageEncryptor.key_len(PAYLOAD_CIPHER))
      ActiveSupport::MessageEncryptor.new(key, cipher: PAYLOAD_CIPHER, serializer: JSON)
    end
  end

  def perform(user_class, email, purpose, ip_address, nonce: nil, payload: nil)
    # The request already answered; a malformed address (a list of recipients) is never mailed.
    return unless email.to_s.match?(Authentication::EmailVerifiable::EMAIL_FORMAT)

    user = user_class.find_by(email:)
    code =
      if purpose.to_s == "sign_up"
        staged = self.class.open_payload(user_class, email, payload) unless user
        user_class.reflect_on_association(:email_codes).klass.issue(purpose:, email:, ip_address:, nonce:, payload: staged) if staged
      else
        user&.issue_email_code(purpose:, ip_address:, nonce:)
      end

    AuthMailer.code(email, code).deliver_now if code
  end

  private
  # Without recipient, code or payload: the SMTP message may quote the address.
  def log_failure(exception)
    detail = SentMailLog.mask_emails(exception.message)
    Rails.logger.error("[mail] code delivery failed error=#{exception.class}: #{detail}")
  end
end
