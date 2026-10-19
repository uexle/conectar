module AccountSettings
  extend ActiveSupport::Concern

  included do
    helper_method :account_settings_path, :email_code_path, :email_verification_available?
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
    else
      toast_alert!(@account_user.errors.full_messages, now: true)
    end

    respond_to do |format|
      format.turbo_stream do
        toast_account_updated!(now: true) if updated
        prepare_account_show
        render "accounts/update", status: (updated ? :ok : :unprocessable_entity)
      end
      format.html do
        if updated
          toast_account_updated!
          redirect_to account_settings_path
        else
          prepare_account_show
          render "accounts/show", status: :unprocessable_entity
        end
      end
    end
  end

  private
  def account_user = current_platform_user
  # Staff keeps the read-only email; portal and tenant turn the card on.
  def email_verification_available? = false

  def prepare_account_show
  end

  def account_params
    values = params.expect(account_user.model_name.param_key.to_sym => [
      :first_name, :last_name, :password, :password_confirmation, :password_challenge, :locale, :appearance
    ])
    return values unless values[:password].blank?

    values.except(:password, :password_confirmation, :password_challenge)
  end
end
