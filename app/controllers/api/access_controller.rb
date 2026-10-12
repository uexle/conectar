class Api::AccessController < Api::BaseController
  before_action :require_api_update, only: :update

  def show
    render_data(serialized_setting)
  end

  def update
    setting = Access::Setting.current
    if setting.update(access_params)
      render_data(serialized_setting(setting))
    else
      render_validation(setting)
    end
  end

  private
  def require_api_update
    return if Current.api_user.allow?(:api, :update, project: "*")

    render_forbidden
  end

  def access_params
    params.require(:data).permit(:jwt_enabled, :basic_enabled)
  end

  def serialized_setting(setting = Access::Setting.current)
    { jwt_enabled: setting.jwt_enabled, basic_enabled: setting.basic_enabled }
  end
end
