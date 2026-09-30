module SignUp
  extend ActiveSupport::Concern

  included do
    layout "auth"
    allow_unauthenticated_access
    redirect_authenticated_users
    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      redirect_to signup_path_for_registration, alert: t("registrations.create.rate_limited")
    }
    helper_method :signup_path_for_registration, :login_path_for_signup, :signup_i18n_scope
  end

  def new
    @signup_user = user_class.new
    render "registrations/new"
  end

  def create
    @signup_user = user_class.new(registration_params)
    if @signup_user.save
      start_new_session_for @signup_user
      redirect_to after_authentication_url
    else
      flash.now[:alert] = @signup_user.errors.full_messages
      render "registrations/new", status: :unprocessable_entity
    end
  end

  private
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

  def signup_i18n_scope
    "registrations.new"
  end
end
