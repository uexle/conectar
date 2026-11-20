# "Data | Structure" between a model's records and its builder, in the top bar for who reads the
# schema (P1). The status and Publish live in the builder itself (ModelBuilder).
class ModelBuilder::Actions < ViewComponent::Base
  # current: :structure (the builder) or :data (the records grid). data_path: the grid, when the
  # model is published and the person may read its records.
  def initialize(model:, project:, current:, data_path: nil)
    @model = model
    @project = project
    @current = current
    @data_path = data_path
  end

  def render? = @data_path.present?

  def call
    desktop = tag.div(class: "flex max-sm:hidden") do
      render Ui::SegmentedControl.new(label: t("model_builder.views.label"), options: views, selected: selected_view, navigation: true)
    end
    safe_join([ desktop, mobile_link ])
  end

  private

  def mobile_link
    label, href, icon = @current == :structure ? [ t("model_builder.views.data"), @data_path, "table" ] :
      [ t("model_builder.views.structure"), structure_path, "tree-structure" ]
    tag.div(class: "flex h-11 items-center sm:hidden") do
      render(Ui::Button.new(variant: :secondary, size: :sm, href:, icon:, inset_touch: true, **data_command)) { label }
    end
  end

  def structure_path = helpers.tenant_model_path(@project, @model)

  def views = [ [ t("model_builder.views.data"), @data_path, data_command ], [ t("model_builder.views.structure"), structure_path ] ]

  def data_command
    return {} unless @current == :structure

    helpers.command_attributes(t("model_builder.views.open_data"), icon: "table")
  end

  def selected_view = @current == :structure ? structure_path : @data_path
end
