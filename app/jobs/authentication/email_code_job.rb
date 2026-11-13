# Issues and sends a one-time code. The code is created here, inside perform, so it never
# travels as a job argument (solid_queue_jobs.arguments and failed_executions keep them).
# It takes the address, not a user: the request does the same work whether or not the
# account exists, which keeps the response (and its time) neutral. The tenant is captured by
# activerecord-tenanted when the job is enqueued from a tenant host.
class Authentication::EmailCodeJob < ApplicationJob
  # nonce and payload (staged sign_up account) are not for the log either.
  self.log_arguments = false

  rescue_from StandardError, with: :log_failure

  def perform(user_class, email, purpose, ip_address, nonce: nil, payload: {})
    # The request already answered; a malformed address (a list of recipients) is never mailed.
    return unless email.to_s.match?(Authentication::EmailVerifiable::EMAIL_FORMAT)

    user = user_class.find_by(email:)
    code =
      if purpose.to_s == "sign_up"
        user_class.reflect_on_association(:email_codes).klass.issue(purpose:, email:, ip_address:, nonce:, payload:) unless user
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
