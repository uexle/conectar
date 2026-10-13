class Api::AccountsController < Api::BaseController
  include Api::UserPayload

  def show
    render_data(serialized_user(Current.api_user, account: true))
  end

  def update
    user = Current.api_user
    user.assign_attributes(account_params)
    if user.save(context: :account)
      apply_user_locale
      render_data(serialized_user(user.reload, account: true))
    else
      render_model_failure(user)
    end
  end

  private
  def account_params
    slice_blank_password(
      require_data.permit(
        :first_name, :last_name, :email, :password, :password_confirmation,
        :password_challenge, :locale, :appearance
      ).to_h.symbolize_keys
    )
  end
end
