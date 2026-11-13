class Portal::AccountsController < PortalController
  include AccountSettings
  helper_method :email_code_path

  private
  def account_host = :portal
  def email_code_path = account_email_code_path
  # Without mail in production the code goes away and Account keeps the read-only email.
  def email_verification_available? = ApplicationMailer.configured?
  def password_definition_available? = true
  def active_sessions_available? = true
  # Connected accounts exist only on the portal and only while the provider has credentials.
  def identities_available? = Authentication::ExternalProvider.configured?
  def identity_path(identity) = account_identity_path(identity)
  def identity_connect_path = Authentication::ExternalProvider.authorization_path
  def reauthentication_path(**params) = new_account_reauthentication_path(**params)
  def active_session_path(session) = account_session_path(session)
  def other_sessions_path = account_other_sessions_path
end
