class StaffRolesController < StaffController
  include RecordScreen

  screen Platform::Role, permission: "admin"

  private
  def collection_path = staff_roles_path

  def record_path(record) = staff_role_path(record)

  def edit_record_path(record) = edit_staff_role_path(record)
end
