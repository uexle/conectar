# Sign in with an email code on the portal and on the tenant (never on admin.*: no route there).
# The including controller defines entry_path, restart_path and login_return_path; user_class comes
# from the surface (Platform::Authentication, Organizations::Authentication).
module Authentication::CodeSignIn
  extend ActiveSupport::Concern

  include Authentication::EmailCodeEntry

  included do
    helper_method :login_return_path, :code_available?
    skip_before_action :require_mail_configured, only: :new
  end

  def new
    render "session_email_codes/new"
  end

  private
  def code_available? = ApplicationMailer.configured?

  def code_purpose
    :sign_in
  end

  def deliver_code(email, nonce)
    enqueue_email_code(user_class, email, code_purpose, nonce:)
  end

  def audit_code_user(email)
    user_class.find_by(email:)
  end

  def complete_code(code, request)
    user = user_class.find_by(email: request["email"])
    user if user&.sign_in_with_email_code(code, nonce: request["nonce"])
  end
end
