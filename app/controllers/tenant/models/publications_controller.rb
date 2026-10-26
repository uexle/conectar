class Tenant::Models::PublicationsController < TenantController
  include Organizations::ProductScope

  before_action :set_schema_model
  before_action :require_schema_update

  def create
    if @model.publish_later
      toast_published!
      redirect_to tenant_model_path(@project, @model)
    else
      prepare_editor
      render "tenant/models/show", status: :unprocessable_entity
    end
  end

  private
  def require_schema_update
    return if current_tenant_user.allow?(:schema, :update, project: @project.identifier)

    render "forbidden", status: :forbidden
  end
end
