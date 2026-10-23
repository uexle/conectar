# Fresh proof of identity for Account actions that have no current password to confirm (defining
# the first password): `new` shows the methods this user has, `create` checks one of them and
# stamps the Session. Included by the portal and tenant reauthentication controllers; each defines
# account_user, account_settings_path, and the paths below. Staff has no such page (password only).
module Authentication::Reauthentication
  extend ActiveSupport::Concern

  included do
    include Authentication::EmailCodeDelivery
    helper_method :reauthentication_path, :reauthentication_form_path, :reauthentication_code_path,
      :reauthentication_methods, :reauthentication_return_to
    before_action :require_mail_configured, only: :create, if: -> { params.key?(:code) }
    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      toast_alert!(:rate_limited)
      redirect_to reauthentication_form_path(return_to: reauthentication_return_to)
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
      toast_alert!(:invalid_credentials)
      redirect_to reauthentication_form_path(return_to: reauthentication_return_to)
    end
  end

  private
  def reauthentication_methods
    methods = []
    methods << :password if account_user.password_set?
    methods << :code if ApplicationMailer.configured?
    methods
  end

  def proven?
    if params.key?(:code)
      account_user.verify_email_code(purpose: :reauthenticate, code: params[:code])
    else
      account_user.password_set? && account_user.authenticate(params.expect(:password)).present?
    end
  end

  # Only a path of this app comes back: anything with a host, scheme or protocol-relative form
  # falls back to Account.
  def reauthentication_return_to
    @reauthentication_return_to ||= internal_path(params[:return_to]) || account_settings_path
  end

  def internal_path(value)
    uri = URI.parse(value.to_s)
    return unless uri.scheme.nil? && uri.host.nil? && uri.path.start_with?("/") && !uri.path.start_with?("//")

    [ uri.path, uri.query ].compact.join("?")
  rescue URI::InvalidURIError
    nil
  end
end
