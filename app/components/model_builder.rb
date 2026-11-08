# The model editor as a builder: the fields on the left (drag or Alt+↑/↓ to reorder, a click opens
# one), the system fields and the unique keys under them, the project's SchemaCanvas in the middle
# (from xl; the other tables are a click away) and the FieldInspector on the right, in a Turbo Frame
# that follows `?field=` / `?key=`. Where the publication stands (the draft, the changes and their
# blocks, the progress, the error, or nothing left to publish) is one PublicationReview in the top
# right corner of the canvas, or of the fields without it, whatever the inspector shows; Publish is
# in its popover. The top bar keeps only Data |
# Structure (ModelBuilder::Actions). model-builder keeps the list marked, the focus and Publish in
# step with the inspector.
class ModelBuilder < ViewComponent::Base
  # The dot of each enumeration color, as the grid draws it (Cell::Enumeration).
  def self.dot_classes
    Organizations::ModelAttribute::ENUM_COLORS.index_with do |color|
      Ui::Status::TONES.fetch(Cell::Enumeration::TONES.fetch(color, :neutral))
    end
  end

  def self.dot_class(color) = dot_classes.fetch(color.to_s, Ui::Status::TONES.fetch(:neutral))

  def self.status(model)
    return "publishing" if model.publication_publishing?
    return "error" if model.publication_error?
    return "unpublished" if model.publication_published? && model.unpublished_changes?
    return "draft" if model.published_at.blank?

    "published"
  end

  # Below lg the table's inspector sits under the list; a field or a key covers the list instead. From lg
  # it shares the row with the list half and half, and from xl both are as wide around the canvas.
  FRAME = "flex min-h-0 flex-col border-ui-border bg-ui-surface " \
          "max-lg:fixed max-lg:inset-0 max-lg:z-40 max-lg:has-[[data-mode=table]]:static max-lg:has-[[data-mode=table]]:flex-none max-lg:has-[[data-mode=table]]:border-t " \
          "lg:w-1/2 lg:shrink-0 lg:border-l xl:w-80 aria-busy:opacity-60"

  # The last row of a list: where the next field or key goes.
  ADD = "flex min-h-9 items-center gap-2 rounded-ui-md border border-dashed border-ui-border-strong px-2 text-ui-body text-ui-text-2 no-underline " \
        "hover:border-ui-text-3 hover:bg-ui-muted hover:text-ui-text #{Ui::Base::FOCUS_RING}"

  # Floats over the top right corner of the canvas, left of the inspector; below lg, of the fields.
  # From xl it sits under the canvas's toolbar (a narrow canvas has no room beside it) until 2xl.
  PENDING = "absolute top-3 right-4 z-30 flex max-w-[calc(100%-2rem)] flex-wrap items-center justify-end gap-2 " \
            "lg:right-[calc(50%+1rem)] xl:top-14 xl:right-[calc(20rem+1rem)] 2xl:top-3"

  def initialize(model:, project:, inspector:, related_models:, can_update:, can_delete:, models: [ model ], new_table: nil)
    @model = model
    @models = models.map { |other| other.id == model.id ? model : other }
    @project = project
    @inspector = inspector
    @related_models = related_models
    @can_update = can_update && !model.publication_publishing?
    @can_delete = can_delete
    @new_table = new_table
  end

  private

  def inspector_component
    FieldInspector.new(**@inspector, model: @model, project: @project, related_models: @related_models,
                       can_update: @can_update, can_delete: @can_delete)
  end

  def endpoints = @model.junction_endpoints

  def fields = @model.model_attributes.select { |attribute| attribute.persisted? && endpoints.exclude?(attribute) }

  def unique_keys = @model.junction? ? [] : @model.unique_keys.select(&:persisted?)

  def selected_field = (@inspector[:attribute]&.id if @inspector[:mode] == :field)

  def selected_key = (@inspector[:unique_key]&.id if @inspector[:mode] == :key)

  def field_url(attribute) = helpers.tenant_model_path(@project, @model, field: attribute.id)

  def key_url(key) = helpers.tenant_model_path(@project, @model, key: key.id)

  def new_field_url = helpers.tenant_model_path(@project, @model, field: "new")

  def new_key_url = helpers.tenant_model_path(@project, @model, key: "new")

  def order_url = helpers.tenant_model_attribute_order_path(@project, @model)

  def advance = { turbo_frame: FieldInspector::FRAME, turbo_action: "advance" }

  # On a draft every field waits for the first publication; the mark says which ones changed after it.
  def pending?(attribute) = @model.published_at.present? && attribute.unpublished?

  def icon_for(attribute) = DataGrid::Column::ICONS.fetch(attribute.kind, "text-aa")

  def kind_label(attribute)
    label = t("model_builder.kinds.#{attribute.kind}")
    return label unless attribute.kind == "relation"

    safe_join([ label, attribute.related_model&.name, (tag.span(t("schema_canvas.junction"), class: "text-ui-accent") if attribute.n_to_n?) ].compact, " ")
  end

  def new_key? = @can_update && !@model.junction? &&
    @model.model_attributes.count { |attribute| attribute.persisted? && attribute.persistable_column? } >= Organizations::ModelUniqueKey::MIN_MEMBERS

  # The columns every table has, then the owner and a junction's two ends: shown, never edited here.
  def system_fields
    rows = [
      [ t("model_builder.built_in.id"), t("model_builder.kinds.integer") ],
      [ t("model_builder.built_in.created_at"), t("model_builder.kinds.datetime") ],
      [ t("model_builder.built_in.updated_at"), t("model_builder.kinds.datetime") ]
    ]
    rows << [ t("model_builder.built_in.owned_by"), t("model_builder.kinds.relation") ] if @model.owned?
    rows + endpoints.map { |attribute| [ attribute.name, kind_label(attribute) ] }
  end

  def key_state(key)
    return "removal_pending" if key.removal_pending?

    key.applied? ? "applied" : "pending"
  end

  def nested_draft? = @model.junction? && @model.published_at.blank?

  # What there is to publish, for whoever reads the schema too: Publish itself is for who may update it.
  def publication
    return @publication if defined?(@publication)

    @publication = (Organizations::Model::Publication.new(@model) unless nested_draft? || !@model.unpublished_changes?)
  end

  def operations = publication&.operations || []

  def review
    PublicationReview.new(status: ModelBuilder.status(@model), model: @model, project: @project, operations:, blocks: operations.any? ? publication.blocks : [],
                          base_errors: @model.errors[:base], error: @model.publication_error, can_publish: @can_update)
  end

  # `new_table`: the New table dialog (a rendered partial) for who may create tables, last in the canvas's toolbar.
  def canvas
    SchemaCanvas.new(models: @models, project: @project, selected: @model, field: selected_field, link_data: advance)
  end
end
