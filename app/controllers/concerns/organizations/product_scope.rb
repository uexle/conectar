module Organizations::ProductScope
  extend ActiveSupport::Concern

  included do
    helper TenantModelsHelper
    before_action :set_product_project
  end

  private
  def set_product_project
    @project = Organizations::Project.find_by!(identifier: params[:project_identifier])
    return if current_tenant_user.permitted_project?(@project.identifier)

    render "forbidden", status: :forbidden
  end

  def set_schema_model
    @model = @project.models.includes(:junction_links, :unique_keys, model_attributes: [ :related_model, :junction_model ]).find(schema_model_id)
  end

  def schema_model_id
    params[:model_id].presence || params[:tenant_model_id].presence || params[:id]
  end

  def prepare_editor
    @attribute ||= Organizations::ModelAttribute.new(model_id: @model.id)
    @related_models = @project.models.catalog.order(:name)
  end

  def permission_context
    return {} unless @project

    { project: @project.identifier }
  end
end
