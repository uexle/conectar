class TenantModelAttributesController < TenantController
  include Organizations::ProductScope

  require_permission "schema"
  before_action :set_schema_model

  def create
    @attribute = @model.model_attributes.new(attribute_params)
    if @attribute.save
      redirect_to tenant_model_path(@project, @model)
    else
      @model.errors.merge!(@attribute.errors)
      prepare_editor
      render "tenant_models/show", status: :unprocessable_entity
    end
  end

  def update
    @attribute = @model.model_attributes.find(params[:id])
    if @attribute.update(attribute_params)
      redirect_to tenant_model_path(@project, @model)
    else
      @model.errors.merge!(@attribute.errors)
      prepare_editor
      render "tenant_models/show", status: :unprocessable_entity
    end
  end

  def destroy
    @attribute = @model.model_attributes.find(params[:id])
    unless @attribute.destroy
      redirect_to tenant_model_path(@project, @model), alert: @attribute.errors.full_messages
      return
    end

    redirect_to tenant_model_path(@project, @model)
  end

  private
  def attribute_params
    params.expect(
      organizations_model_attribute: [
        :name, :identifier, :kind, :required, :unique, :cardinality, :related_model_id, :enum_values
      ]
    ).tap do |attrs|
      if attrs[:enum_values].is_a?(String)
        attrs[:enum_values] = attrs[:enum_values].split(/\r?\n/).map(&:strip).reject(&:blank?)
      end
      if attrs.key?(:related_model_id)
        attrs[:related_model_id] = attrs[:related_model_id].presence
      end
      attrs[:cardinality] = attrs[:cardinality].presence if attrs.key?(:cardinality)
      if attrs.key?(:required)
        attrs[:required] = ActiveModel::Type::Boolean.new.cast(attrs[:required])
      end
      if attrs.key?(:unique)
        attrs[:unique] = ActiveModel::Type::Boolean.new.cast(attrs[:unique])
      end
    end
  end
end
