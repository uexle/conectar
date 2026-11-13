# The tenant's open sign up (Settings → Authentication), by email code; Google has its own
# controller (Tenant::GoogleSignUpsController). Off, none of it exists. On with a full plan or no
# way open, the screen says it is unavailable. An email that already has an account here gets the
# same answer as a new one, and no code.
class Tenant::RegistrationsController < TenantController
  include Authentication::SignUp

  prepend_before_action -> { head :not_found unless sign_up_methods.sign_up_enabled }
  prepend_before_action -> { head :not_found unless sign_up_methods.email_sign_up? }, only: :create
  before_action -> { redirect_to tenant_signup_path if Organizations::User.plan_limit_reached? }, only: :create

  private
  def user_class
    Organizations::User
  end

  def sign_up_methods
    @sign_up_methods ||= Organizations::Setting[:authentication]
  end

  # The account is created where the code is checked; here, only "taken" would tell an address apart.
  def valid_registration?(user)
    super
    user.errors.delete(:email, :taken)
    user.errors.empty?
  end

  def signup_available?
    sign_up_methods.email_sign_up? && !Organizations::User.plan_limit_reached?
  end

  def signup_with_password?
    sign_up_methods.password_enabled
  end

  def identity_path_for_signup
    tenant_google_sign_up_path if sign_up_methods.google_sign_up? && !Organizations::User.plan_limit_reached?
  end

  def signup_path_for_registration
    tenant_signup_path
  end

  def signup_code_path
    tenant_registration_email_code_path
  end

  def login_path_for_signup
    tenant_login_path
  end

  def signup_i18n_scope
    "tenant_registrations.new"
  end
end
