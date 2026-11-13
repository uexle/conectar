module Authentication::SignIn
  extend ActiveSupport::Concern

  included do
    layout "auth"
    allow_unauthenticated_access only: %i[ new create ]
    redirect_authenticated_users only: %i[ new create ]
    limit_rate :sign_in, only: :create, with: -> {
      toast_alert!(:rate_limited)
      redirect_to login_path_for_session
    }
    helper_method :password_sign_in?, :login_path_for_session, :signup_path_for_session, :password_path_for_session,
      :code_path_for_session, :identity_path_for_session, :session_home_path, :session_i18n_scope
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
      audit_failed_attempt("session.sign_in_failed", email: session_params[:email], user: user || user_class.find_by(email: session_params[:email]), metadata: { method: :password })
      flash[:auth_error] = "invalid_credentials"
      redirect_to login_path_for_session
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

  # The email and password form; only the tenant can turn it off (Settings → Authentication).
  def password_sign_in?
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

  # Only the surfaces that offer the email code define it (never staff). Without mail the target screen says it is unavailable.
  def code_path_for_session
  end

  # Only the portal offers the identity provider (never staff or tenant); hidden without credentials.
  def identity_path_for_session
  end

  def session_home_path
    root_path
  end

  def session_i18n_scope
    "sessions.new"
  end
end
