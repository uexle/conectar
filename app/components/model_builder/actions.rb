# The page header of a model: "Data | Structure" between its records and its builder, and, on the
# builder, the status and Publish. Publish stays explicit; model-builder disables it while the
# inspector has changes not saved yet.
class ModelBuilder::Actions < ViewComponent::Base
  PUBLISH = "model-builder-publish"

  # current: :structure (the builder) or :data (the records grid). data_path: the grid, when the
  # model is published and the person may read its records.
  def initialize(model:, project:, current:, data_path: nil, can_update: false)
    @model = model
    @project = project
    @current = current
    @data_path = data_path
    @can_update = can_update
  end

  private

  def structure? = @current == :structure

  def structure_path = helpers.tenant_model_path(@project, @model)

  def views
    [ [ t("model_builder.views.data"), @data_path ], [ t("model_builder.views.structure"), structure_path ] ] if @data_path
  end

  def selected_view = structure? ? structure_path : @data_path

  def status = ModelBuilder.status(@model)

  def publish?
    structure? && @can_update && !@model.publication_publishing? && !(@model.junction? && @model.published_at.blank?) && @model.unpublished_changes?
  end

  def blocked? = Organizations::Model::Publication.new(@model).blocks.any?
end
