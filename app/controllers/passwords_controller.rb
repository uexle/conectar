class PasswordsController < ApplicationController
  layout "auth"
  allow_unauthenticated_access
  before_action :set_platform_user_by_token, only: %i[ edit update ]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_password_path, alert: t("passwords.create.rate_limited") }

  def new
  end

  def create
    platform_user = Platform::User.find_by(email: params.expect(:email))
    PasswordsMailer.reset(platform_user).deliver_later if platform_user

    redirect_to new_password_path, notice: t(".sent")
  end

  def edit
  end

  def update
    if @platform_user.update(password_params)
      @platform_user.sessions.destroy_all
      redirect_to login_path, notice: t(".reset")
    else
      redirect_to edit_password_path(params[:token]), alert: @platform_user.errors.full_messages
    end
  end

  private
  def set_platform_user_by_token
    @platform_user = Platform::User.find_by_password_reset_token!(params[:token])
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    redirect_to new_password_path, alert: t("passwords.edit.invalid")
  end

  def password_params
    { password: params.expect(:password), password_confirmation: params.expect(:password_confirmation) }
  end
end
