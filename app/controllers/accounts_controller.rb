class AccountsController < ApplicationController
  layout "dashboard"

  def show
    @platform_user = current_platform_user
  end

  def update
    @platform_user = current_platform_user
    @platform_user.assign_attributes(account_params)
    updated = @platform_user.save(context: :account)
    if updated
      I18n.locale = @platform_user.locale if @platform_user.locale.present?
      flash.now[:notice] = t(".updated")
    else
      flash.now[:alert] = @platform_user.errors.full_messages
    end

    respond_to do |format|
      format.turbo_stream { render :update, status: (updated ? :ok : :unprocessable_entity) }
      format.html do
        if updated
          redirect_to account_path, notice: t(".updated")
        else
          render :show, status: :unprocessable_entity
        end
      end
    end
  end

  private
  def account_params = params.expect(platform_user: [ :first_name, :last_name, :email, :password, :password_confirmation, :password_challenge, :locale, :appearance ])
end
