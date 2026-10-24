class TenantSettingsController < TenantController
  require_permission "settings"

  before_action :set_access

  def show
  end

  def update
    if @access.update(access_params)
      toast_settings_updated!
      redirect_to tenant_settings_path
    else
      toast_alert!(@access.errors.full_messages, now: true)
      render :show, status: :unprocessable_content
    end
  end

  private
  def set_access
    @access = Organizations::Setting[:access]
  end

  def access_params
    params.expect(access: [ :jwt_enabled, :basic_enabled ])
  end
end
