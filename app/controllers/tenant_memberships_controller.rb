class TenantMembershipsController < TenantController
  require_permission "access"

  def create
    group = Organizations::Group.find(params[:group_id])
    group.memberships.create!(organizations_user_id: params.expect(:organizations_user_id))
    redirect_to tenant_group_path(group)
  rescue ActiveRecord::RecordInvalid => error
    redirect_to tenant_group_path(group), alert: error.record.errors.full_messages
  end

  def destroy
    membership = Organizations::Membership.find(params[:id])
    group = membership.group
    if group.protected_record? && group.memberships.one?
      redirect_to tenant_group_path(group), alert: t("groups.last_member")
    else
      membership.destroy!
      redirect_to tenant_group_path(group)
    end
  end
end
