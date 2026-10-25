# The order of the fields, dragged in the builder: it applies right away, without publishing.
class Tenant::Models::AttributeOrdersController < TenantController
  include Organizations::ProductScope

  require_permission "schema"
  before_action :set_schema_model

  def update
    if @model.reorder_attributes(params.expect(attribute_ids: []))
      head :no_content
    else
      render json: { errors: @model.errors.full_messages }, status: :unprocessable_entity
    end
  end
end
