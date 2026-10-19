module AccountSettings
  extend ActiveSupport::Concern
  include RecentAuthentication

  included do
    helper_method :account_settings_path, :email_code_path, :email_verification_available?,
      :password_definition_available?, :active_sessions_available?, :active_session_path,
      :other_sessions_path, :identities_available?
    before_action :require_recent_authentication, only: :update, if: :defining_password?
  end

  def show
    @account_user = account_user
    prepare_account_show
    render "accounts/show"
  end

  def update
    @account_user = account_user
    @account_user.assign_attributes(account_params)
    updated = @account_user.save(context: :account)
    if updated
      I18n.locale = @account_user.locale if @account_user.locale.present?
    else
      toast_alert!(@account_user.errors.full_messages, now: true)
    end

    respond_to do |format|
      format.turbo_stream do
        toast_account_updated!(now: true) if updated
        prepare_account_show
        render "accounts/update", status: (updated ? :ok : :unprocessable_entity)
      end
      format.html do
        if updated
          toast_account_updated!
          redirect_to account_settings_path
        else
          prepare_account_show
          render "accounts/show", status: :unprocessable_entity
        end
      end
    end
  end

  private
  def account_user = current_platform_user
  # Capabilities per surface. Staff keeps the read-only email and the password-only Account;
  # portal and tenant turn the email card and the "define password" path on.
  def email_verification_available? = false
  def password_definition_available? = false
  def active_sessions_available? = false
  def identities_available? = false

  def prepare_account_show
    @account_sessions = account_user.sessions.live.by_activity.to_a if active_sessions_available?
    @account_identities = account_user.identities.to_a if identities_available?
  end

  # An account without a password has none to confirm, so setting the first one needs a recent
  # authentication (password change keeps asking for the current password).
  def defining_password?
    return false unless password_definition_available? && !account_user.password_set?

    # A malformed body (a string instead of the form hash) falls through to params.expect: 400.
    values = params[account_user.model_name.param_key]
    values.respond_to?(:key?) && values[:password].present?
  end

  def account_params
    values = params.expect(account_user.model_name.param_key.to_sym => [
      :first_name, :last_name, :password, :password_confirmation, :password_challenge, :locale, :appearance
    ])
    values = values.except(:password_challenge) unless account_user.password_set?
    return values if values[:password].present? && (account_user.password_set? || password_definition_available?)

    values.except(:password, :password_confirmation, :password_challenge)
  end
end
