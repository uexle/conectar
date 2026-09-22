class StaffUsersController < StaffController
  include RecordScreen

  screen Platform::User, permission: "platform_users"

  private
  def collection_path = staff_users_path

  def record_path(record) = staff_user_path(record)

  def edit_record_path(record) = edit_staff_user_path(record)

  def screen_params
    values = super
    return values unless action_name == "update" && values[:password].blank?

    values.except(:password, :password_confirmation)
  end
end
