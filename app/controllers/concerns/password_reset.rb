module PasswordReset
  extend ActiveSupport::Concern

  included do
    layout "auth"
    allow_unauthenticated_access
    redirect_authenticated_users
    rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
      redirect_to password_request_path, alert: t("passwords.create.rate_limited")
    }
    before_action :set_reset_user_by_token, only: %i[ edit update ]
    helper_method :password_request_path, :password_update_path, :password_login_path
  end

  def new
    render "passwords/new"
  end

  def create
    user = user_class.find_by(email: params.expect(:email))
    PasswordsMailer.reset(user, edit_password_url_for(user)).deliver_later if user

    redirect_to password_request_path, notice: t("passwords.create.sent")
  end

  def edit
    render "passwords/edit"
  end

  def update
    if @reset_user.update(password_params)
      @reset_user.sessions.destroy_all
      redirect_to password_login_path, notice: t("passwords.update.reset")
    else
      redirect_to password_edit_path, alert: @reset_user.errors.full_messages
    end
  end

  private
  def set_reset_user_by_token
    @reset_user = user_class.find_by_password_reset_token!(params[:token])
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    redirect_to password_request_path, alert: t("passwords.edit.invalid")
  end

  def password_params
    { password: params.expect(:password), password_confirmation: params.expect(:password_confirmation) }
  end

  def user_class
    raise NotImplementedError, "#{self.class} must define #user_class"
  end

  def password_request_path
    new_password_path
  end

  def password_update_path
    update_password_path(params[:token])
  end

  def password_edit_path
    edit_password_path(params[:token])
  end

  def password_login_path
    login_path
  end

  def edit_password_url_for(user)
    edit_password_url(user.password_reset_token, **surface_url_options)
  end

  def surface_url_options
    options = { host: request.host, protocol: request.ssl? ? "https" : "http" }
    options[:port] = request.port unless [ 80, 443 ].include?(request.port)
    options
  end
end
