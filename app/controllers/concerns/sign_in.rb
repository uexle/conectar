module SignIn
  extend ActiveSupport::Concern

  included do
    layout "auth"
    allow_unauthenticated_access only: %i[ new create ]
    redirect_authenticated_users only: %i[ new create ]
    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      redirect_to login_path_for_session, alert: t("sessions.create.rate_limited")
    }
    helper_method :login_path_for_session, :signup_path_for_session, :password_path_for_session,
      :session_home_path, :session_i18n_scope
  end

  def new
    render "sessions/new"
  end

  def create
    user = user_class.authenticate_by(session_params)
    if user && session_allowed?(user)
      start_new_session_for user
      redirect_to after_authentication_url
    else
      redirect_to login_path_for_session, alert: t("sessions.create.invalid")
    end
  end

  def destroy
    terminate_session
    redirect_to login_path_for_session, status: :see_other
  end

  private
  def session_params
    { email: params.expect(:email), password: params.expect(:password) }
  end

  def session_allowed?(_user)
    true
  end

  def user_class
    raise NotImplementedError, "#{self.class} must define #user_class"
  end

  def login_path_for_session
    login_path
  end

  def signup_path_for_session
  end

  def password_path_for_session
  end

  def session_home_path
    root_path
  end

  def session_i18n_scope
    "sessions.new"
  end
end
