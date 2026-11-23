# Public sign up, on the portal and in a tenant with open sign up: nothing is created before the
# email code. `create` validates, stages the account in the code (names and the bcrypt digest, never
# the password) and sends the code; the registration email codes controller creates the user when
# the code is right.
module Authentication::SignUp
  extend ActiveSupport::Concern

  include Authentication::BrowserBoundCode
  include Authentication::EmailCodeDelivery

  included do
    layout "auth"
    allow_unauthenticated_access
    redirect_authenticated_users
    limit_rate :sign_up, only: :create, with: -> {
      toast_alert!(:rate_limited)
      redirect_to signup_path_for_registration
    }
    before_action :require_mail_configured, only: :create
    helper_method :signup_path_for_registration, :login_path_for_signup, :signup_i18n_scope, :signup_available?,
      :identity_path_for_signup, :signup_with_password?
  end

  def new
    @signup_user = user_class.new
    render "registrations/new"
  end

  def create
    @signup_user = user_class.new(registration_params)
    return render_invalid_registration unless valid_registration?(@signup_user)

    if email_code_throttled?(@signup_user.email, code_purpose)
      toast_alert!(:rate_limited)
      redirect_to signup_path_for_registration
    else
      send_signup_code(@signup_user)
      redirect_to signup_code_path
    end
  end

  private
  def code_purpose
    :sign_up
  end

  # The password is required here when the form asks for it (the model allows none, for staff-made
  # accounts and for a tenant with the password turned off). An email that already has an account
  # gets the same answer as a new one: the job sees the account and sends nothing, so "taken" never
  # reaches the form (the account itself is only created where the code is checked).
  def valid_registration?(user)
    user.valid?
    user.errors.delete(:email, :taken)
    if signup_with_password?
      user.errors.add(:password, :blank) if user.password.blank?
      user.errors.add(:password_confirmation, :blank) if user.password_confirmation.blank?
    end
    user.errors.empty?
  end

  def signup_with_password?
    true
  end

  def signup_code_path
    registration_email_code_path
  end

  # The messages sit under each field (Ui::Field reads the model errors).
  def render_invalid_registration
    render "registrations/new", status: :unprocessable_entity
  end

  def send_signup_code(user)
    nonce = remember_code_request(user.email)
    payload = { first_name: user.first_name, last_name: user.last_name, password_digest: user.password_digest }.compact
    enqueue_email_code(user_class, user.email, code_purpose, nonce:, payload:)
  end

  def signup_available?
    ApplicationMailer.configured?
  end

  def registration_params
    fields = %i[ first_name last_name email ]
    fields += %i[ password password_confirmation ] if signup_with_password?
    params.expect(user_class.model_name.param_key => fields)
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
