class AccountsController < PortalController
  include AccountSettings

  private
  def account_settings_path = account_path
  def email_code_path = account_email_code_path
  # Without mail in production the card disappears and Account keeps the read-only email.
  def email_verification_available? = ApplicationMailer.configured?
  def password_definition_available? = true
  def active_sessions_available? = true
  def active_session_path(session) = account_session_path(session)
  def other_sessions_path = account_other_sessions_path
  def reauthentication_form_path(**params) = new_account_reauthentication_path(**params)
end
