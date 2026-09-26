class TenantAccessController < TenantController
  require_permission "access", only: :show

  def show
  end
end
