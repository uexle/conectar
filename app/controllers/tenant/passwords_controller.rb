class Tenant::PasswordsController < TenantController
  include Authentication::PasswordReset

  private
  def user_class
    Organizations::User
  end

  def password_request_path
    new_tenant_password_path
  end

  def password_update_path
    update_tenant_password_path(params[:token])
  end

  def password_edit_path
    edit_tenant_password_path(params[:token])
  end

  def password_login_path
    tenant_login_path
  end

  def edit_password_url_for(user)
    edit_tenant_password_url(user.password_reset_token, **surface_url_options)
  end
end
