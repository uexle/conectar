class TenantRolesController < TenantController
  include RecordScreen

  screen Organizations::Role, permission: "access"

  private
  def collection_path = tenant_roles_path

  def record_path(record) = tenant_role_path(record)

  def edit_record_path(record) = edit_tenant_role_path(record)
end
