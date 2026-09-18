class AccountsController < ApplicationController
  layout "dashboard"

  def show
    @platform_user = current_platform_user
  end

  def update
    @platform_user = current_platform_user
    if @platform_user.update(account_params)
      I18n.locale = @platform_user.locale if @platform_user.locale.present?
      redirect_to account_path, notice: t(".updated")
    else
      flash.now[:alert] = @platform_user.errors.full_messages
      render :show, status: :unprocessable_entity
    end
  end

  private
  def account_params = params.expect(platform_user: [ :first_name, :last_name, :email, :password, :password_confirmation, :locale ])
end
