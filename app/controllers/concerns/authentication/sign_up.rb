# Public sign up: nothing is created before the email code. `create` validates, stages the
# account in the code (names and the bcrypt digest, never the password) and sends the code;
# RegistrationEmailCodesController creates the user when the code is right.
module Authentication::SignUp
  extend ActiveSupport::Concern

  include Authentication::BrowserBoundCode
  include Authentication::EmailCodeDelivery

  included do
    layout "auth"
    allow_unauthenticated_access
    redirect_authenticated_users
    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      toast_alert!(:rate_limited)
      redirect_to signup_path_for_registration
    }
    before_action :require_mail_configured, only: :create
    helper_method :signup_path_for_registration, :login_path_for_signup, :signup_i18n_scope, :signup_available?,
      :identity_path_for_signup
  end

  def new
    @signup_user = user_class.new
    render "registrations/new"
  end

  def create
    @signup_user = user_class.new(registration_params)
    return render_invalid_registration unless @signup_user.valid?

    if email_code_throttled?(@signup_user.email, code_purpose)
      toast_alert!(:rate_limited)
      redirect_to signup_path_for_registration
    else
      send_signup_code(@signup_user)
      redirect_to registration_email_code_path
    end
  end

  private
  def code_purpose
    :sign_up
  end

  def render_invalid_registration
    toast_alert!(@signup_user.errors.full_messages, now: true)
    render "registrations/new", status: :unprocessable_entity
  end

  def send_signup_code(user)
    nonce = remember_code_request(user.email)
    payload = { first_name: user.first_name, last_name: user.last_name, password_digest: user.password_digest }.compact
    Authentication::EmailCodeJob.perform_later(user_class, user.email, code_purpose, request.remote_ip, nonce:, payload:)
  end

  def signup_available?
    ApplicationMailer.configured?
  end

  def registration_params
    params.expect(user_class.model_name.param_key => [ :first_name, :last_name, :email, :password, :password_confirmation ])
  end

  def user_class
    raise NotImplementedError, "#{self.class} must define #user_class"
  end

  def signup_path_for_registration
    signup_path
  end

  def login_path_for_signup
    login_path
  end

  # Only the portal offers the identity provider; Google signs up without the email code.
  def identity_path_for_signup
  end

  def signup_i18n_scope
    "registrations.new"
  end
end
