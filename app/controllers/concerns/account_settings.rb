module AccountSettings
  extend ActiveSupport::Concern

  included do
    helper_method :account_settings_path
  end

  def show
    @account_user = account_user
    prepare_account_show
    render "accounts/show"
  end

  def update
    @account_user = account_user
    @account_user.assign_attributes(account_params)
    updated = @account_user.save(context: :account)
    if updated
      I18n.locale = @account_user.locale if @account_user.locale.present?
      flash.now[:notice] = t("accounts.update.updated")
    else
      flash.now[:alert] = @account_user.errors.full_messages
    end

    respond_to do |format|
      format.turbo_stream do
        prepare_account_show
        render "accounts/update", status: (updated ? :ok : :unprocessable_entity)
      end
      format.html do
        if updated
          redirect_to account_settings_path, notice: t("accounts.update.updated")
        else
          prepare_account_show
          render "accounts/show", status: :unprocessable_entity
        end
      end
    end
  end

  private
  def account_user = current_platform_user

  def prepare_account_show
  end

  def account_params
    values = params.expect(account_user.model_name.param_key.to_sym => [
      :first_name, :last_name, :email, :password, :password_confirmation, :password_challenge, :locale, :appearance
    ])
    return values unless values[:password].blank?

    values.except(:password, :password_confirmation, :password_challenge)
  end
end
