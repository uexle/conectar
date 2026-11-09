# Fresh proof of identity for Account actions that have no current password to confirm (defining
# the first password): `new` shows the methods this user has, `create` checks one of them and
# stamps the Session. Included by the portal and tenant reauthentication controllers; each defines
# account_user, account_settings_path, and the paths below. Staff has no such page (password only).
module Authentication::Reauthentication
  extend ActiveSupport::Concern

  # Why the page was opened, a closed list: the page names the action from i18n and never shows
  # the value it received.
  REASONS = %w[ other_sessions set_password connect_google disconnect_google ].freeze

  included do
    include Authentication::EmailCodeDelivery
    layout "auth"
    helper_method :reauthentication_path, :reauthentication_form_path, :reauthentication_code_path,
      :reauthentication_methods, :reauthentication_method, :reauthentication_code_sent?,
      :reauthentication_return_to, :reauthentication_reason, :reauthentication_state, :account_settings_path
    before_action :require_mail_configured, only: :create, if: -> { params.key?(:code) }
    limit_rate :reauthentication, only: :create, with: -> {
      toast_alert!(:rate_limited)
      redirect_to reauthentication_form_path(**reauthentication_state(**retry_state))
    }
  end

  def new
    render "reauthentications/new"
  end

  def create
    if proven?
      Current.session.reauthenticate!
      redirect_to reauthentication_return_to
    else
      flash[:auth_error] = "invalid_credentials"
      redirect_to reauthentication_form_path(**reauthentication_state(**retry_state))
    end
  end

  private
  def reauthentication_methods
    methods = []
    methods << :password if account_user.password_set?
    methods << :code if ApplicationMailer.configured?
    methods
  end

  # The method on screen: the one asked for (`via`) when the user has it, else the first one.
  def reauthentication_method
    methods = reauthentication_methods
    methods.find { |method| method.to_s == params[:via] } || methods.first
  end

  def reauthentication_code_sent?
    reauthentication_method == :code && params[:sent].present?
  end

  # What the page carries from one step to the next (method switch, code sent, a wrong answer).
  def reauthentication_state(**overrides)
    { return_to: reauthentication_return_to, reason: reauthentication_reason, via: params[:via].presence }.merge(overrides).compact
  end

  # Back to the method just tried: a wrong code keeps the code form open.
  def retry_state = params.key?(:code) ? { via: :code, sent: 1 } : { via: :password }

  def reauthentication_reason
    params[:reason].to_s if REASONS.include?(params[:reason].to_s)
  end

  def proven?
    if params.key?(:code)
      account_user.verify_email_code(purpose: :reauthenticate, code: params[:code])
    else
      account_user.password_set? && account_user.authenticate(params.expect(:password)).present?
    end
  end

  # Only a path of this app comes back, with its query and anchor (the tab and section it left):
  # anything with a host, scheme or protocol-relative form falls back to Account.
  def reauthentication_return_to
    @reauthentication_return_to ||= internal_path(params[:return_to]) || account_settings_path
  end

  def internal_path(value)
    uri = URI.parse(value.to_s)
    return unless uri.scheme.nil? && uri.host.nil? && uri.path.start_with?("/") && !uri.path.start_with?("//")

    [ uri.path, uri.query ].compact.join("?") + (uri.fragment ? "##{uri.fragment}" : "")
  rescue URI::InvalidURIError
    nil
  end
end
