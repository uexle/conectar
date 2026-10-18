class TenantSettingsController < TenantController
  require_permission "api"

  def show
    @setting = Access::Setting.current
  end

  def update
    @setting = Access::Setting.current
    if @setting.update(setting_params)
      toast_settings_updated!
      redirect_to tenant_settings_path
    else
      toast_alert!(@setting.errors.full_messages, now: true)
      render :show, status: :unprocessable_content
    end
  end

  private
  def setting_params
    params.expect(access_setting: [ :jwt_enabled, :basic_enabled ])
  end
end
