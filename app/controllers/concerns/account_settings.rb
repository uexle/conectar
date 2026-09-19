module AccountSettings
  extend ActiveSupport::Concern

  included do
    helper_method :account_settings_path
  end

  def show
    @platform_user = current_platform_user
    render "accounts/show"
  end

  def update
    @platform_user = current_platform_user
    @platform_user.assign_attributes(account_params)
    updated = @platform_user.save(context: :account)
    if updated
      I18n.locale = @platform_user.locale if @platform_user.locale.present?
      flash.now[:notice] = t("accounts.update.updated")
    else
      flash.now[:alert] = @platform_user.errors.full_messages
    end

    respond_to do |format|
      format.turbo_stream { render "accounts/update", status: (updated ? :ok : :unprocessable_entity) }
      format.html do
        if updated
          redirect_to account_settings_path, notice: t("accounts.update.updated")
        else
          render "accounts/show", status: :unprocessable_entity
        end
      end
    end
  end

  private
  def account_params = params.expect(platform_user: [ :first_name, :last_name, :email, :password, :password_confirmation, :password_challenge, :locale, :appearance ])
end
