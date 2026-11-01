# A record beside the grid (`?record=` on the list): its header (model and id, ↑/↓, open in its own
# page, close), then the title with Edit and Delete and the tabs (:show): Fields with every value,
# Files when the model has files, and one per relation. Or the RecordForm (:edit, :new), or "not
# found" (:missing). It lives in the `record_panel` Turbo Frame; record-panel moves between rows and
# keeps the focus. `url` maps query changes to the list's path, as in the grid; `relations:` is the
# RecordPanel::Relations of the record, which RecordForm uses too; `tabs:` are the relation tabs
# (its #tabs when not given). `surface: :page` is the record's own page: the same panel, full width,
# its links going to the page and its forms answering there (Tenant::RecordsController).
class RecordPanel < ViewComponent::Base
  MODES = %i[show edit new missing].freeze
  FRAME = "record_panel"
  # Shown values that draw like their grid cell; text wraps here instead.
  CELLS = DataGrid::Column::CELLS.except("relation", "file")
  # The title line of the panel, in the show and the edit alike: the title and, on its right, the
  # actions (Edit; or Cancel and Save).
  TITLE_ROW = "flex shrink-0 flex-wrap items-center gap-x-3 gap-y-2 px-4 pt-4 pb-3"
  TITLE = "min-w-0 flex-[1_1_12rem] break-words text-ui-section font-semibold text-ui-text outline-none"
  # Characters past which a text takes the whole line on the page.
  WIDE_TEXT = 80

  def initialize(record:, mode:, model:, project:, url:, relations:, query: {}, tab: nil, tabs: nil, surface: :panel, can_update: false, can_delete: false)
    raise ArgumentError, "#{self.class.name} mode: is one of #{MODES.inspect}" unless MODES.include?(mode)
    raise ArgumentError, "#{self.class.name} surface: is :panel or :page" unless %i[panel page].include?(surface)

    @record = record
    @mode = mode
    @model = model
    @project = project
    @url = url
    @relations = relations
    @query = query
    @tabs = tabs
    @surface = surface
    @tab = tab.to_s
    @can_update = can_update
    @can_delete = can_delete
  end

  private

  def show? = @mode == :show
  def form? = @mode == :edit || @mode == :new
  def missing? = @mode == :missing
  def page? = @surface == :page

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

  # Links that change the record shown also change the address; the others stay in the frame. The
  # page has no frame: they are visits.
  def advance = page? ? {} : { turbo_frame: FRAME, turbo_action: "advance" }

  # Forms leave the frame: the list refreshes (a morph, the grid keeps its scroll) with the panel.
  def form_data = { turbo_frame: "_top", turbo_action: "replace" }

  def rules = @record.class.catalog_rules

  def value_rules = rules.reject { |rule| rule[:kind] == "file" }

  def file_rules = rules.select { |rule| rule[:kind] == "file" }

  def owner_rule
    { kind: "relation", identifier: "owned_by", column: "owned_by_id" } if @record.class.reflect_on_association(:owned_by)
  end

  def field_rules = [ *value_rules, owner_rule, *file_rules ].compact

  def relation_tabs = @tabs ||= @relations.tabs

  # [key, title] of every tab; Fields first, it has no key in the address.
  def tabs
    [ [ "fields", t("record_panel.fields") ], ([ "files", t("record_panel.files") ] if file_rules.any?),
      *relation_tabs.map { |relation| [ relation[:key], relation[:title] ] } ].compact
  end

  # The tab in the address when there is one by that key; Fields otherwise.
  def current_tab = @current_tab ||= tabs.map(&:first).include?(@tab) ? @tab : "fields"

  def tab_url(key) = key == "fields" ? panel_url : panel_url(tab: key)

  def tab_rules = current_tab == "files" ? file_rules : field_rules

  def relation_list = relation_tabs.find { |relation| relation[:key] == current_tab }&.dig(:list)&.call

  def label(rule) = helpers.formable_label(@record, rule[:identifier] == "owned_by" ? "owned_by" : rule[:column])

  def value(rule)
    case rule[:kind]
    when "relation" then relation_value(rule)
    when "file" then file_value(rule)
    when *CELLS.keys then cell_value(rule)
    else text_value(rule)
    end || empty
  end

  # A text long enough to read better across the page's two columns.
  def wide?(rule)
    return false unless page? && rule[:kind] == "text"

    text = @record.public_send(rule[:column]).to_s
    text.length > WIDE_TEXT || text.include?("\n")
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
    related = @relations.related(rule)
    return unless related

    text = related.respond_to?(:display_label) ? related.display_label : related.name
    href = @relations.related_path(rule, related)
    render(Ui::Chip.new(href:, data: ({ turbo_frame: "_top" } if href))) { text }
  end

  def file_value(rule)
    attachment = @record.public_send(rule[:identifier])
    return unless attachment.attached?

    link_to attachment.filename.to_s, helpers.rails_blob_path(attachment, expires_in: Organizations::Model::Entry::FILE_URL_TTL),
      class: "break-all text-ui-text underline-offset-2 hover:underline #{Ui::Base::FOCUS_RING}", data: { turbo: false }
  end
end
