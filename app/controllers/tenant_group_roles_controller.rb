class TenantGroupRolesController < TenantController
  require_permission "access"

  def create
    group = Organizations::Group.find(params[:group_id])
    group.group_roles.create!(role_id: params.expect(:role_id))
    redirect_to tenant_group_path(group)
  rescue ActiveRecord::RecordInvalid => error
    redirect_to tenant_group_path(group), alert: error.record.errors.full_messages
  end

  def destroy
    link = Organizations::GroupRole.find(params[:id])
    group = link.group
    if link.group.protected_record? && link.role.protected_record?
      redirect_to tenant_group_path(group), alert: t("groups.protected_link")
    else
      link.destroy!
      redirect_to tenant_group_path(group)
    end
  end
end
