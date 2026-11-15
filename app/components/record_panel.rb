# A record beside the grid (`?record=` on the list): its header (model and id, ↑/↓, open in its own
# page, close), then the title with Edit and Delete and the tabs (:show): Fields with every value,
# Files when the model has files, and one per relation. Or the RecordForm (:edit, :new), or "not
# found" (:missing). It lives in the `record_panel` Turbo Frame; record-panel moves between rows and
# keeps the focus. `url` maps query changes to the list's path, as in the grid; `relations:` is the
# RecordPanel::Relations of the record, which RecordForm uses too; `tabs:` are the relation tabs
# (its #tabs when not given). `history:` is given only to who may read the trail: a callable that
# reads its latest events, called only when History, the last tab, is the one shown (HistoryTimeline,
# summary, closed by a link to the History tab of the record's page).
class RecordPanel < ViewComponent::Base
  MODES = %i[show edit new missing].freeze
  FRAME = "record_panel"
  # The title line of the panel, in the show and the edit alike: the title and, on its right, the
  # actions (Edit; or Cancel and Save).
  # 16 px from the sides below sm and 20 from it, 20 on top, as in every panel (style.md, Painéis).
  TITLE_ROW = "flex shrink-0 flex-wrap items-center gap-x-3 gap-y-2 px-4 pt-5 pb-3 sm:px-5"
  TITLE = "min-w-0 flex-[1_1_12rem] break-words text-ui-page font-semibold text-ui-text #{Ui::Base::FOCUS_RING}"
  # The body under the tabs, on the same sides as the title.
  BODY = "px-4 py-4 sm:px-5"

  def initialize(record:, mode:, model:, project:, url:, relations:, query: {}, tab: nil, tabs: nil, can_update: false, can_delete: false, history: nil)
    raise ArgumentError, "#{self.class.name} mode: is one of #{MODES.inspect}" unless MODES.include?(mode)

    @record = record
    @mode = mode
    @model = model
    @project = project
    @url = url
    @relations = relations
    @query = query
    @tabs = tabs
    @tab = tab.to_s
    @can_update = can_update
    @can_delete = can_delete
    @history = history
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

  def page_url(**changes) = helpers.tenant_record_path(@project, @model.identifier, @record, **@query.except("page", :page).symbolize_keys, **changes)

  def history? = current_tab == RecordPage::HISTORY

  def history_timeline
    HistoryTimeline.new(density: :summary, **@history.call, entry_class: @record.class, retry_url: tab_url(RecordPage::HISTORY),
      more_url: page_url(tab: RecordPage::HISTORY))
  end

  def member_url = helpers.tenant_record_path(@project, @model.identifier, @record, **@query.symbolize_keys)

  def form_url = @mode == :new ? helpers.tenant_records_path(@project, @model.identifier, **@query.symbolize_keys) : member_url

  # Links that change the record shown also change the address; the others stay in the frame.
  def advance = { turbo_frame: FRAME, turbo_action: "advance" }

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
      *relation_tabs.map { |relation| [ relation[:key], relation[:title] ] }, ([ RecordPage::HISTORY, t("record_page.history") ] if @history) ].compact
  end

  # The tab in the address when there is one by that key; Fields otherwise.
  def current_tab = @current_tab ||= tabs.map(&:first).include?(@tab) ? @tab : "fields"

  def tab_url(key) = key == "fields" ? panel_url : panel_url(tab: key)

  def tab_rules = current_tab == "files" ? file_rules : field_rules

  def relation_list = relation_tabs.find { |relation| relation[:key] == current_tab }&.dig(:list)&.call

  def label(rule) = @record.class.human_attribute_name(rule[:identifier] == "owned_by" ? "owned_by" : rule[:column])
end
