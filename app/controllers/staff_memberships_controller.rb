class StaffMembershipsController < StaffController
  require_permission "admin"

  def create
    group = Platform::Group.find(params[:group_id])
    user = Platform::User.find(params.expect(:platform_user_id))
    if group.restricted?
      Platform::Membership.grant_restricted!(platform_user: user, group:)
    else
      group.memberships.create!(platform_user: user)
    end
    redirect_to staff_group_path(group)
  rescue ActiveRecord::RecordInvalid => error
    redirect_to staff_group_path(group), alert: error.record.errors.full_messages
  end

  def destroy
    membership = Platform::Membership.find(params[:id])
    group = membership.group
    if group.protected_record? && group.memberships.one?
      redirect_to staff_group_path(group), alert: t("groups.last_member")
    else
      membership.destroy!
      redirect_to staff_group_path(group)
    end
  end
end
