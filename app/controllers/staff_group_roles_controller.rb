class StaffGroupRolesController < StaffController
  require_permission "admin"

  def create
    group = Platform::Group.find(params[:group_id])
    group.group_roles.create!(role_id: params.expect(:role_id))
    redirect_to staff_group_path(group)
  rescue ActiveRecord::RecordInvalid => error
    redirect_to staff_group_path(group), alert: error.record.errors.full_messages
  end

  def destroy
    link = Platform::GroupRole.find(params[:id])
    group = link.group
    if link.group.protected_record? && link.role.protected_record?
      redirect_to staff_group_path(group), alert: t("groups.protected_link")
    else
      link.destroy!
      redirect_to staff_group_path(group)
    end
  end
end
