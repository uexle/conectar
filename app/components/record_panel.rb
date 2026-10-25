# A record beside the grid (`?record=` on the list): its header (model and id, ↑/↓, open in its own
# page, close), then the values in groups with a Related tab (:show), the RecordForm (:edit, :new),
# or "not found" (:missing). It lives in the `record_panel` Turbo Frame; record-panel moves between
# rows and keeps the focus. `url` maps query changes to the list's path, as in the grid; `related:`
# says whether the record has N:N or inverse lists (the Related tab); `choices_url` goes to RecordForm.
class RecordPanel < ViewComponent::Base
  MODES = %i[show edit new missing].freeze
  FRAME = "record_panel"
  # Shown values that draw like their grid cell; text wraps here instead.
  CELLS = DataGrid::Column::CELLS.except("relation", "file")

  def initialize(record:, mode:, model:, project:, url:, choices_url:, query: {}, tab: nil, related: false, can_update: false, can_delete: false)
    raise ArgumentError, "#{self.class.name} mode: is one of #{MODES.inspect}" unless MODES.include?(mode)

    @record = record
    @mode = mode
    @model = model
    @project = project
    @url = url
    @choices_url = choices_url
    @query = query
    @related = related
    @tab = tab == "related" && mode == :show ? :related : :fields
    @can_update = can_update
    @can_delete = can_delete
  end

  private

  def show? = @mode == :show
  def form? = @mode == :edit || @mode == :new
  def missing? = @mode == :missing

  # Changes when the panel shows something else, so record-panel moves the focus only then. A new
  # form, or one back with errors, is always something else: the focus goes to its first field (or
  # the first error) again.
  def key
    fresh = @mode == :new || @record&.errors&.any?
    [ @mode, @record&.id, (SecureRandom.hex(4) if fresh) ].compact.join("-")
  end

  def kicker
    return t("record_panel.new", model: @model.name) if @mode == :new
    return @model.name if missing?

    "#{@model.name} ##{@record.id}"
  end

  def title = @mode == :new ? t("record_panel.new_title") : helpers.record_label(@record)

  def panel_url(**changes) = @url.call(record: @record&.id, edit: nil, tab: nil, **changes)

  def close_url = @url.call(record: nil, edit: nil, tab: nil)

  def page_url = helpers.tenant_record_path(@project, @model.identifier, @record)

  def member_url = helpers.tenant_record_path(@project, @model.identifier, @record, **@query.symbolize_keys)

  def form_url = @mode == :new ? helpers.tenant_records_path(@project, @model.identifier, **@query.symbolize_keys) : member_url

  # Links that change the record shown also change the address; the others stay in the frame.
  def advance = { turbo_frame: FRAME, turbo_action: "advance" }

  # Forms leave the frame: the list refreshes (a morph, the grid keeps its scroll) with the panel.
  def form_data = { turbo_frame: "_top", turbo_action: "replace" }

  def formable = Formable::Form.new(@record, mode: @mode == :new ? :new : (show? ? :show : :edit))

  def rules = @record.class.catalog_rules

  def value_rules = rules.reject { |rule| rule[:kind] == "file" }

  def file_rules = rules.select { |rule| rule[:kind] == "file" }

  def owner_rule
    { kind: "relation", identifier: "owned_by", column: "owned_by_id" } if @record.class.reflect_on_association(:owned_by)
  end

  def value_groups
    [ [ :fields, [ *value_rules, owner_rule ].compact ], [ :files, file_rules ] ].reject { |_, items| items.empty? }
  end

  def label(rule) = helpers.formable_label(@record, rule[:identifier] == "owned_by" ? "owned_by" : rule[:column])

  def value(rule)
    case rule[:kind]
    when "relation" then relation_value(rule)
    when "file" then file_value(rule)
    when *CELLS.keys then cell_value(rule)
    else text_value(rule)
    end || empty
  end

  def empty = tag.span("—", class: "text-ui-text-3")

  def text_value(rule)
    raw = @record.public_send(rule[:column])
    kind = Organizations::AttributeKind.fetch(rule[:kind])
    tag.span(kind.format(raw).to_s, class: "whitespace-pre-line break-words") unless kind.empty_value?(raw)
  end

  def cell_value(rule)
    column = DataGrid::Column.new(key: rule[:column], label: "", icon: "", cell: CELLS.fetch(rule[:kind]), rule:)
    html = render(column.cell(@record))
    html.presence
  end

  # A chip with the display field; a link to the related record when the person may read it.
  def relation_value(rule)
    related = helpers.record_related(@record, rule)
    return unless related

    text = related.respond_to?(:display_label) ? related.display_label : related.name
    href = helpers.record_related_path(rule, related)
    render(Ui::Chip.new(href:, data: ({ turbo_frame: "_top" } if href))) { text }
  end

  def file_value(rule)
    attachment = @record.public_send(rule[:identifier])
    return unless attachment.attached?

    link_to attachment.filename.to_s, helpers.record_file_url(attachment),
      class: "break-all text-ui-text underline-offset-2 hover:underline #{Ui::Base::FOCUS_RING}", data: { turbo: false }
  end

  def related? = @related

  def related_lists = helpers.record_show_lists(formable)
end
