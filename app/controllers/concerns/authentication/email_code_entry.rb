# The code screen: `create` asks for a code (and resends it), `show` is the "type the code" page,
# `update` checks it. Asking answers the same whether or not an account exists; the code is issued
# and mailed by Authentication::EmailCodeJob. Not MFA: see docs/architecture/decisions/0001.
# The including controller defines code_purpose, entry_path, restart_path,
# deliver_code(email, nonce) and complete_code(code, request).
module Authentication::EmailCodeEntry
  extend ActiveSupport::Concern

  include Authentication::BrowserBoundCode
  include Authentication::EmailCodeDelivery

  included do
    layout "auth"
    allow_unauthenticated_access
    redirect_authenticated_users
    before_action :require_mail_configured
    limit_rate :email_code_request, only: :create, with: :respond_rate_limited
    limit_rate :email_code_verify, only: :update, with: :respond_rate_limited
    before_action :require_code_request, only: %i[ show update ]
    helper_method :entry_path, :restart_path, :pending_email, :code_purpose, :resend_wait_seconds
  end

  def show
    render "email_code_entries/show"
  end

  def create
    email = normalized_email(params[:email] || code_request&.fetch("email"))
    return redirect_to restart_path if email.nil?
    return respond_rate_limited if email_code_throttled?(email, code_purpose)

    if deliver_code(email, remember_code_request(email))
      redirect_to entry_path
    else
      forget_code_request
      redirect_to restart_path
    end
  end

  def update
    user = complete_code(params.expect(:code), code_request)
    if user
      start_new_session_for user, method: :code
      forget_code_request
      redirect_to after_authentication_url
    else
      reject_code
    end
  end

  private
  def require_code_request
    return if code_request

    toast_alert!(:email_code_invalid)
    redirect_to restart_path
  end

  def pending_email
    code_request["email"]
  end

  # Every wrong code counts here too, so the screen behaves the same for an address without an
  # account; the row's own attempts (atomic) are the real limit.
  def reject_code
    audit_rejected_code
    attempts = code_request["attempts"].to_i + 1
    if attempts >= Authentication::OneTimeCode::MAX_ATTEMPTS
      forget_code_request
      toast_alert!(:email_code_exhausted)
      redirect_to restart_path
    else
      remember_code_request(pending_email, nonce: code_request["nonce"], attempts:, sent_at: code_request["sent_at"])
      toast_alert!(:email_code_invalid)
      redirect_to entry_path
    end
  end

  # The email only picks the target (account or fingerprint); the typed code is never recorded.
  def audit_rejected_code
    email = pending_email
    audit_failed_attempt("session.sign_in_failed", email:, user: audit_code_user(email), metadata: { method: :code, purpose: code_purpose })
  end

  def audit_code_user(_email)
  end

  def respond_rate_limited
    toast_alert!(:rate_limited)
    redirect_to(code_request ? entry_path : restart_path)
  end
end
