module Organizations::ProductScope
  extend ActiveSupport::Concern

  included do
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
    @related_models = @project.models.catalog.order(:name)
    @schema_models = schema_models
    @inspector = inspector
  end

  # Every table of the project with its fields, for the SchemaCanvas.
  def schema_models
    @project.models.includes(model_attributes: :related_model)
  end

  # What the builder's inspector shows: the field or the key sent back with errors, else `?field=`
  # (an attribute id, or `new`) or `?key=` (a unique key id, or `new`), else the table. An id of
  # another model, a junction's endpoint or `new` without `update` is "not found".
  def inspector
    return { mode: :field, attribute: @attribute } if @attribute
    return { mode: :key, unique_key: @unique_key } if @unique_key

    field, key = params[:field], params[:key]
    found =
      if field.is_a?(String)
        attribute = field == "new" ? (Organizations::ModelAttribute.new(model_id: @model.id) if schema_editable?) : catalog_attribute(field)
        { mode: :field, attribute: } if attribute
      elsif key.is_a?(String)
        unique_key = key == "new" ? (Organizations::ModelUniqueKey.new(model_id: @model.id) if schema_editable?) : @model.unique_keys.find { |k| k.id.to_s == key }
        { mode: :key, unique_key: } if unique_key && !@model.junction?
      else
        { mode: :table }
      end
    found || { mode: :missing }
  end

  def catalog_attribute(id)
    endpoints = @model.junction_endpoints
    @model.model_attributes.find { |attribute| attribute.id.to_s == id && endpoints.exclude?(attribute) }
  end

  def schema_editable?
    current_tenant_user.allow?(:schema, :update, project: @project.identifier) && !@model.publication_publishing?
  end

  def permission_context
    return {} unless @project

    { project: @project.identifier }
  end
end
