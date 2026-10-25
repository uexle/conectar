# The right side of the model builder, in the `field_inspector` Turbo Frame: the table itself (name,
# display field, owner; :table), one field (:field) or one unique key (:key), each as a form with
# Save and Discard at the bottom, or "not found" (:missing). The rules of what a field may still
# change are the model's (applied, relax, tighten); this only draws them. Forms leave the frame:
# the page comes back with the same selection, or with the errors beside the controls.
class FieldInspector < ViewComponent::Base
  MODES = %i[table field key missing].freeze
  FRAME = "field_inspector"
  FORM = "field-inspector-form"

  def initialize(mode:, model:, project:, attribute: nil, unique_key: nil, related_models: [], can_update: false, can_delete: false)
    raise ArgumentError, "#{self.class.name} mode: is one of #{MODES.inspect}" unless MODES.include?(mode)

    @mode = mode
    @model = model
    @project = project
    @attribute = attribute
    @unique_key = unique_key
    @related_models = related_models
    @can_update = can_update && !model.publication_publishing?
    @can_delete = can_delete && !model.publication_publishing?
  end

  private

  def table? = @mode == :table
  def field? = @mode == :field
  def key? = @mode == :key
  def missing? = @mode == :missing

  # Changes when the inspector shows something else, so model-builder moves the focus only then; a
  # form back with errors is always something else.
  def key
    subject = field? ? @attribute : @unique_key
    [ @mode, (subject&.id || ("new" if subject)), (SecureRandom.hex(4) if unsaved?) ].compact.join("-")
  end

  # Back with errors: what the form holds is what was sent, not what is saved.
  def unsaved?
    record = { table: @model, field: @attribute, key: @unique_key }[@mode]
    record.present? && record.errors.any?
  end

  def selected_param
    return { field: @attribute.id || "new" } if field?
    return { key: @unique_key.id || "new" } if key?

    {}
  end

  def kicker = t("field_inspector.kickers.#{@mode}")

  def identifier
    return @model.identifier if table?
    return @attribute.identifier if field? && @attribute.persisted?

    nil
  end

  def title
    case @mode
    when :table then @model.name
    when :field then @attribute.persisted? ? @attribute.name_was.presence || @attribute.name : t("field_inspector.new_field")
    when :key then @unique_key.persisted? ? @unique_key.label : t("field_inspector.new_key")
    else t("field_inspector.missing.title")
    end
  end

  def builder_url(**query) = helpers.tenant_model_path(@project, @model, **query)

  def close_url = builder_url

  def advance = { turbo_frame: FRAME, turbo_action: "advance" }

  # Forms leave the frame: the builder comes back whole, with the list and the pending changes.
  def form_data = { turbo_frame: "_top", turbo_action: "advance" }

  def editable?
    return false unless @can_update
    return !@unique_key.applied? if key?

    !missing?
  end

  def deletable?
    return false unless @can_delete

    case @mode
    when :table then @model.published_at.blank?
    when :field then @attribute.persisted? && !@attribute.applied? && @attribute.unique_key_members.none?
    when :key then @unique_key.persisted? && !@unique_key.removal_pending?
    else false
    end
  end

  def delete_url
    case @mode
    when :table then helpers.tenant_model_path(@project, @model)
    when :field then helpers.tenant_model_attribute_path(@project, @model, @attribute)
    else helpers.tenant_model_unique_key_path(@project, @model, @unique_key)
    end
  end

  def delete_label = t("field_inspector.delete.#{@mode}")

  def form_options
    case @mode
    when :table
      { model: @model, url: helpers.tenant_model_path(@project, @model), method: :patch }
    when :field
      url = @attribute.persisted? ? helpers.tenant_model_attribute_path(@project, @model, @attribute) : helpers.tenant_model_attributes_path(@project, @model)
      { model: @attribute, url:, method: @attribute.persisted? ? :patch : :post }
    else
      url = @unique_key.persisted? ? helpers.tenant_model_unique_key_path(@project, @model, @unique_key) : helpers.tenant_model_unique_keys_path(@project, @model)
      { model: @unique_key, url:, method: @unique_key.persisted? ? :patch : :post }
    end
  end

  def save_label = (field? && @attribute.new_record?) || (key? && @unique_key.new_record?) ? t("field_inspector.create") : t("field_inspector.save")

  # Discard reloads what is saved; a new one has nothing saved, so it goes back to the table.
  def discard_url
    new_record = (field? && @attribute.new_record?) || (key? && @unique_key.new_record?)
    new_record ? close_url : builder_url(**selected_param)
  end

  # Errors with no control of their own (the record as a whole, the enumeration's values).
  def loose_errors
    record = { table: @model, field: @attribute, key: @unique_key }[@mode]
    return [] unless record

    # The table's own errors (publication, delete) show above the builder.
    own = table? ? %i[name display_attribute_id base] :%i[name kind related_model_id cardinality default_value backfill_value junction_name]
    record.errors.reject { |error| own.include?(error.attribute) }.map(&:full_message).uniq
  end

  # Field ------------------------------------------------------------------------------------------

  def locked? = @attribute.applied_at.present?

  def required_locked? = locked? && !(@attribute.relaxable_required? || @attribute.tightenable_required?)

  def unique_locked? = locked? && !(@attribute.relaxable_unique? || @attribute.tightenable_unique?)

  def cardinality_locked? = locked? && !(@attribute.relaxable_cardinality? || @attribute.tightenable_cardinality?)

  def disabled?(lock = false) = !@can_update || lock

  def kind_options = Organizations::ModelAttribute::KINDS.map { |kind| [ t("model_builder.kinds.#{kind}"), kind ] }

  def cardinality_options
    cardinalities = Organizations::ModelAttribute::CARDINALITIES
    cardinalities = cardinalities.excluding("n_to_n") if @model.junction?
    cardinalities &= %w[ one_to_one n_to_one ] if @attribute.relaxable_cardinality? || @attribute.tightenable_cardinality?
    cardinalities.map { |cardinality| [ t("model_builder.cardinalities.#{cardinality}"), cardinality ] }
  end

  def related_model_options = @related_models.map { |model| [ model.name, model.id ] }

  def enum_entries
    entries = @attribute.enum_entries
    entries.empty? ? [ { "value" => "", "color" => "ghost" } ] : entries
  end

  def color_options = Organizations::ModelAttribute::ENUM_COLORS.map { |color| [ t("model_builder.enum_colors.#{color}"), color ] }

  def dot_class(color) = ModelBuilder.dot_class(color)

  def required_hint
    t("model_builder.hints.required_published") if @model.published_at.present? && !required_locked?
  end

  def unique_hint
    t("model_builder.hints.unique_tighten") if @attribute.tightenable_unique?
  end

  def backfill? = @attribute.tightenable_required? && @attribute.accepts_backfill?

  # One control per kind that takes a value, as [kind, control]; schema-attribute keeps only the one
  # of the kind chosen. Numbers stay text (what was typed comes back as typed on an error); a date
  # shows in the locale's format when what is stored is one. Each is tied to the hint and the error.
  def value_controls(name, error: nil)
    value = @attribute.public_send(name)
    input_name = "organizations_model_attribute[#{name}]"
    label = t("activerecord.attributes.organizations/model_attribute.#{name}")
    aria = { label:, describedby: [ value_hint_id(name), (value_error_id(name) if error) ].compact.join(" "), invalid: (true if error) }.compact
    own = ->(kind, **extra) { { name: input_name, id: "organizations_model_attribute_#{name}_#{kind}", disabled: !@can_update, aria:, **extra } }
    date = Date.iso8601(value.to_s) rescue nil
    yes_no = [ [ t("model_builder.yes"), "true" ], [ t("model_builder.no"), "false" ] ]
    [
      [ "text", Ui::Input.new(value:, **own.call("text")) ],
      [ "integer", Ui::Input.new(value:, inputmode: :numeric, **own.call("integer")) ],
      [ "decimal", Ui::Input.new(value:, inputmode: :decimal, **own.call("decimal")) ],
      [ "date", Ui::DateInput.new(value: date&.iso8601, **own.call("date")) ],
      [ "boolean", Ui::Select.new(selected: value, options: yes_no, include_blank: true, **own.call("boolean")) ],
      [ "enumeration", Ui::Select.new(selected: value, options: enum_value_options, include_blank: true, **own.call("enumeration")) ]
    ]
  end

  def value_hint_id(name) = "organizations_model_attribute_#{name}-hint"

  def value_error_id(name) = "organizations_model_attribute_#{name}-error"

  # A select needs options; an enumeration without values yet gets the blank one only.
  def enum_value_options = @attribute.enum_value_names.presence || [ [ "", "" ] ]

  # Key --------------------------------------------------------------------------------------------

  def key_candidates = @model.model_attributes.select { |attribute| attribute.persisted? && attribute.persistable_column? }

  def key_state
    return "removal_pending" if @unique_key.removal_pending?

    @unique_key.applied? ? "applied" : "pending"
  end

  # Table ------------------------------------------------------------------------------------------

  def display_options = [ [ t("model_builder.display_default"), "" ], *@model.display_attribute_choices.map { |attribute| [ attribute.name, attribute.id ] } ]

  def owned_locked? = @model.junction? || (@model.published_at.present? && @model.owned?)

  def owned_hint = t(@model.junction? ? "model_builder.hints.junction_owner" : "model_builder.hints.owner")

  def nested_draft? = @model.junction? && @model.published_at.blank?

  def plan_usage
    return unless Platform::Organization.limited_for?(Tenancy::Record.current_tenant)

    t("model_builder.plan_usage", count: Organizations::Model.counted_toward_plan_limit.count, limit: Organizations::Model::PLAN_LIMIT)
  end
end
