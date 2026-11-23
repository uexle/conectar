class Tenant::Models::AttributesController < TenantController
  include Organizations::ProductScope

  require_permission "schema"
  before_action :set_schema_model

  def create
    @attribute = @model.model_attributes.new(attribute_params)
    if @attribute.save_with_junction
      toast_created!
      redirect_to tenant_model_path(@project, @model, field: @attribute.id)
    else
      prepare_editor
      render "tenant/models/show", status: :unprocessable_entity
    end
  end

  def update
    @attribute = @model.model_attributes.find(params[:id])
    if @attribute.update(attribute_params)
      toast_updated!
      redirect_to tenant_model_path(@project, @model, field: @attribute.id)
    else
      prepare_editor
      render "tenant/models/show", status: :unprocessable_entity
    end
  end

  def destroy
    @attribute = @model.model_attributes.find(params[:id])
    unless @attribute.destroy
      toast_alert!(@attribute.errors.full_messages)
      redirect_to tenant_model_path(@project, @model, field: @attribute.id)
      return
    end

    toast_deleted!
    redirect_to tenant_model_path(@project, @model)
  end

  private
  def attribute_params
    raw = params.require(:organizations_model_attribute)
    raw.permit(
      :name, :kind, :required, :unique, :cardinality, :related_model_id, :junction_name, :default_value, :backfill_value, :history_values
    ).tap do |attrs|
      attrs[:enum_values] = enum_values_from(raw[:enum_values]) if raw.key?(:enum_values)
      if attrs.key?(:related_model_id)
        attrs[:related_model_id] = attrs[:related_model_id].presence
      end
      attrs[:cardinality] = attrs[:cardinality].presence if attrs.key?(:cardinality)
      if attrs.key?(:kind) && Organizations::ModelAttribute::DEFAULT_KINDS.exclude?(attrs[:kind])
        attrs[:default_value] = nil
        attrs[:backfill_value] = nil
      end
      if attrs.key?(:required)
        attrs[:required] = ActiveModel::Type::Boolean.new.cast(attrs[:required])
      end
      if attrs.key?(:unique)
        attrs[:unique] = ActiveModel::Type::Boolean.new.cast(attrs[:unique])
      end
    end
  end

  def enum_values_from(raw)
    case raw
    when String
      raw.split(/\r?\n/).map(&:strip).reject(&:blank?)
    when Array
      raw.filter_map { |item| enum_entry_from(item) }
    when ActionController::Parameters, Hash
      values = raw.respond_to?(:to_unsafe_h) ? raw.to_unsafe_h : raw
      values.sort_by { |key, _| key.to_i }.filter_map { |_, item| enum_entry_from(item) }
    else
      []
    end
  end

  def enum_entry_from(item)
    case item
    when String
      item
    when ActionController::Parameters
      item.permit(:value, :color).to_h.stringify_keys.slice("value", "color")
    when Hash
      item.to_h.stringify_keys.slice("value", "color")
    end
  end
end
