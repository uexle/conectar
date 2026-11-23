module AccountSettings
  extend ActiveSupport::Concern
  include Authentication::RecentAuthentication

  PREFERENCES = %w[locale appearance grid_density keyboard_shortcuts].freeze
  # The attributes each section draws a control for, which show their own error.
  CONTROLLED_ATTRIBUTES = {
    profile: %i[ first_name last_name ],
    security: %i[ password password_confirmation password_challenge ],
    preferences: %i[ locale appearance grid_density keyboard_shortcuts ]
  }.freeze

  included do
    helper_method :account_user, :account_settings_path, :account_host, :account_sections, :email_verification_available?,
      :email_status_available?, :password_definition_available?, :active_sessions_available?, :active_session_path,
      :other_sessions_path, :identities_available?, :identity_path, :identity_connect_path, :reauthentication_form_path
    before_action -> { require_recent_authentication(reason: :set_password) }, only: :update, if: :defining_password?
  end

  def show
    @account_user = account_user
    prepare_account_show
    render "accounts/show"
  end

  # Each section has its own form. A copy of the person, so the shell and the page's header keep the
  # saved name beside a rejected form.
  def update
    @account_user = account_user.class.find(account_user.id)
    @account_user.assign_attributes(account_params)
    @account_section = submitted_section
    updated = @account_user.save(context: :account)
    if updated
      account_user.reload
      I18n.locale = @account_user.locale if @account_user.locale.present?
    else
      toast_alert_without_control!(@account_user, controlled_account_attributes)
    end

    respond_to do |format|
      format.turbo_stream do
        if !updated
          prepare_account_show
          render "accounts/update", status: :unprocessable_entity
        elsif refreshes_shell?
          toast_account_updated!
          # This response asks the submitting browser itself to refresh.
          render turbo_stream: turbo_stream.refresh(request_id: nil, method: :morph, scroll: :preserve)
        elsif @account_section == :preferences
          toast_account_updated!(now: true)
          render "accounts/update"
        else
          reload_account
        end
      end
      format.html do
        if updated
          reload_account
        else
          prepare_account_show
          render "accounts/show", status: :unprocessable_entity
        end
      end
    end
  end

  private
  # Capabilities per surface. Staff keeps the read-only email in Profile and the password-only
  # Security; portal and tenant turn on the email row and the "define password" path.
  def email_verification_available? = false
  def password_definition_available? = false
  def active_sessions_available? = false
  def identities_available? = false
  def email_status_available? = account_host != :staff

  # The sections of this surface, in order: they make both the page and its side navigation.
  def account_sections
    [
      :profile,
      (:groups if @account_groups),
      :preferences,
      (:security if account_user.password_set? || password_definition_available?),
      (:sessions if active_sessions_available?)
    ].compact
  end

  def prepare_account_show
    @account_sessions = account_user.sessions.live.by_activity.to_a if active_sessions_available?
    @account_identities = account_user.identities.to_a if identities_available?
  end

  # What came in says which form sent it, and so which section a rejected form draws again.
  def submitted_section
    keys = params[account_user.model_name.param_key].keys
    return :security if keys.include?("password")

    keys.intersect?(PREFERENCES) ? :preferences : :profile
  end

  def controlled_account_attributes
    attributes = CONTROLLED_ATTRIBUTES.fetch(@account_section)
    account_user.password_set? ? attributes : attributes - %i[ password_challenge ]
  end

  # Language and shortcuts reach the whole shell; appearance and density only need a stream.
  def refreshes_shell?
    @account_section == :preferences && (@account_user.saved_change_to_locale? || @account_user.saved_change_to_keyboard_shortcuts?)
  end

  # A regular navigation opens the section that was just saved.
  def reload_account
    toast_account_updated!
    redirect_to account_section_path(@account_section), status: :see_other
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
      :first_name, :last_name, :password, :password_confirmation, :password_challenge, :locale, :appearance, :grid_density, :keyboard_shortcuts
    ])
    values = values.except(:password_challenge) unless account_user.password_set?
    return values if values[:password].present? && (account_user.password_set? || password_definition_available?)

    values.except(:password, :password_confirmation, :password_challenge)
  end
end
