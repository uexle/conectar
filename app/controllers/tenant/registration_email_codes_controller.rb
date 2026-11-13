# Confirms the tenant's open sign up by email: the account is only created once the code is right,
# in `members`. The first code is asked for by Tenant::RegistrationsController; here the browser
# resends it and types it. The way in is checked again at every step: a switch turned off since the
# code was sent ends here too.
class Tenant::RegistrationEmailCodesController < TenantController
  include Authentication::EmailCodeEntry

  prepend_before_action -> { head :not_found unless sign_up_methods.email_sign_up? }
  before_action -> { redirect_to tenant_signup_path if Organizations::User.plan_limit_reached? }, only: %i[ create update ]

  private
  def code_purpose = :sign_up
  def entry_path = tenant_registration_email_code_path
  def restart_path = tenant_signup_path

  def sign_up_methods
    @sign_up_methods ||= Organizations::Setting[:authentication]
  end

  # The staged account (names and password digest) lives in the previous code row. An address that
  # already has an account here has none, and the answer is the same as for one that does (no mail).
  def deliver_code(email, nonce)
    staged = Organizations::EmailCode.sign_up.where(user_id: nil, email:).order(:id).last
    enqueue_email_code(Organizations::User, email, code_purpose, nonce:, payload: staged.payload) if staged
    true
  end

  def complete_code(code, request)
    user = Organizations::User.sign_up_with_email_code(email: request["email"], code:, nonce: request["nonce"],
      password: sign_up_methods.password_enabled)
    return unless user&.persisted?

    audit_authentication("account.signed_up", auditable: user, actor: user, metadata: { method: :email_code })
    user
  end
end
