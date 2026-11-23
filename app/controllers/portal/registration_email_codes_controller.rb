# Confirms a public sign up: the account is only created once the code is right. The first code
# is asked for by Portal::RegistrationsController (Authentication::SignUp); here the browser resends it and types it.
class Portal::RegistrationEmailCodesController < ApplicationController
  include Authentication::EmailCodeEntry

  private
  def code_purpose = :sign_up
  def entry_path = registration_email_code_path
  def restart_path = signup_path

  # The staged account (names and password digest) lives in the previous code row. An address that
  # already has an account has none: the job still goes, without payload, and sends nothing.
  def deliver_code(email, nonce)
    staged = Platform::EmailCode.sign_up.where(user_id: nil, email:).order(:id).last
    enqueue_email_code(Platform::User, email, code_purpose, nonce:, payload: staged&.payload)
  end

  def complete_code(code, request)
    user = Platform::User.sign_up_with_email_code(email: request["email"], code:, nonce: request["nonce"])
    return unless user&.persisted?

    audit_authentication("account.signed_up", auditable: user, actor: user)
    user
  end
end
