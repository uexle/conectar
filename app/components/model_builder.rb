# The model editor as a builder: the fields on the left (drag or Alt+↑/↓ to reorder, a click opens
# one), the system fields and the unique keys under them, the project's SchemaCanvas in the middle
# (from xl; the other tables are a click away) and the FieldInspector on the right, in a Turbo Frame
# that follows `?field=` / `?key=`. What stops or waits for the publication (errors, publishing, the
# pending changes and their blocks) folds into a pill in the top right corner of the canvas, or of
# the fields without it; the status and Publish sit by it, so what is left to publish and the button
# that publishes it are one place, whatever the inspector shows. The top bar keeps only Data |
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

  STATUS_TONES = { "draft" => :neutral, "unpublished" => :warning, "publishing" => :accent, "published" => :success, "error" => :danger }.freeze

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
  PENDING = "absolute top-3 right-4 z-30 flex max-w-[calc(100%-2rem)] flex-wrap items-center justify-end gap-2 " \
            "lg:right-[calc(50%+1rem)] xl:right-[calc(20rem+1rem)]"

  PUBLISH = "model-builder-publish"

  def initialize(model:, project:, inspector:, related_models:, can_update:, can_delete:, models: [ model ])
    @model = model
    @models = models.map { |other| other.id == model.id ? model : other }
    @project = project
    @inspector = inspector
    @related_models = related_models
    @can_update = can_update && !model.publication_publishing?
    @can_delete = can_delete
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

    [ label, attribute.related_model&.name, (t("model_builder.cardinalities.n_to_n") if attribute.n_to_n?) ].compact.join(" · ")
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

  def publication
    return @publication if defined?(@publication)

    pending = @can_update && !nested_draft? && @model.unpublished_changes?
    @publication = (Organizations::Model::Publication.new(@model) if pending)
  end

  def status = self.class.status(@model)

  # Who may update it, with something to publish, outside a publication and not on a junction draft.
  def publish? = publication.present?

  def publish_blocked? = publication.blocks.any?

  def operations = publication&.operations || []

  def blocks = operations.any? ? publication.blocks : []

  def base_errors = @model.errors[:base]

  def waiting? = base_errors.any? || @model.publication_publishing? || @model.publication_error? || operations.any?

  def pending_tone
    return :danger if base_errors.any? || @model.publication_error?
    return :warning if blocks.any?

    @model.publication_publishing? ? :accent : :info
  end

  # The spacing of each part of the pending panel, between its dividers.
  PART = "py-2.5 first:pt-0 last:pb-0"

  # One part of the pending panel: a Callout's icon and text without its frame, the panel being the one.
  def pending_part(tone, title: nil, **html, &block)
    look = Ui::Callout::TONES.fetch(tone)
    tag.div(role: (tone == :danger ? "alert" : "note"), class: "flex items-start gap-2.5 #{PART}", **html) do
      text = [ (tag.p(title, class: "text-ui-body font-medium text-ui-text") if title), (tag.div(capture(&block), class: "text-ui-cell text-ui-text-2") if block) ]
      helpers.icon(look.fetch(:icon), class: "mt-0.5 size-4 shrink-0 #{look.fetch(:color)}", "aria-hidden": "true") +
        tag.div(safe_join(text.compact), class: "flex min-w-0 flex-col gap-0.5")
    end
  end

  PENDING_ICONS = { danger: "warning-circle", warning: "warning", accent: "arrow-clockwise", info: "info" }.freeze
  PENDING_COLORS = { danger: "text-ui-danger", warning: "text-ui-warning", accent: "text-ui-accent", info: "text-ui-text-2" }.freeze

  def pending_summary
    parts = []
    parts << t("model_builder.summary.publishing") if @model.publication_publishing?
    parts << t("model_builder.summary.failed") if @model.publication_error?
    parts << t("model_builder.summary.errors", count: base_errors.size) if base_errors.any?
    parts << t("model_builder.summary.pending", count: operations.size) if operations.any?
    parts << t("model_builder.summary.blocks", count: blocks.size) if blocks.any?
    parts.join(" · ")
  end

  # An error says itself: the panel opens with it.
  def pending_open? = base_errors.any? || @model.publication_error?

  def canvas
    SchemaCanvas.new(models: @models, project: @project, selected: @model, field: selected_field, link_data: advance)
  end
end
