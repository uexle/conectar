# The standalone page for reading, editing or creating a record in the tenant. `history:` is given
# only to who may read the trail: a callable that reads a page of it (HistoryTimeline, full), called
# only when History, the last tab, is the one shown; that tab then counts the events.
class RecordPage < ViewComponent::Base
  RELATIONS_FRAME = "record_page_relations"
  HISTORY = "history"
  WIDE_TEXT = 80

  def initialize(record:, mode:, model:, project:, relations:, query: {}, neighbors: [ nil, nil ],
                 tab: nil, title: nil, can_update: false, can_delete: false, history: nil, api_reference_path: nil)
    @record = record
    @mode = mode
    @model = model
    @project = project
    @relations = relations
    @query = query.symbolize_keys
    @previous_id, @next_id = neighbors
    @tab = tab
    @title = title
    @can_update = can_update
    @can_delete = can_delete
    @history = history
    @api_reference_path = api_reference_path
  end

  private

  def show? = @mode == :show
  def new? = @mode == :new
  def title = @title || (new? ? t("record_panel.new_title") : helpers.record_label(@record))
  def kicker = new? ? @model.name : "#{@model.name} · ##{@record.id}"
  def field_rows
    @record.class.catalog_rules.chunk { |rule| wide?(rule) }.flat_map do |wide, rules|
      rules.each_slice(wide ? 1 : 2).to_a
    end
  end

  def owner
    @record.owned_by if @record.class.reflect_on_association(:owned_by)
  end

  def field_label(rule) = @record.class.human_attribute_name(rule[:column])

  def wide?(rule)
    return true if rule[:kind] == "file"
    return false unless rule[:kind] == "text"

    value = @record.public_send(rule[:column]).to_s
    value.length > WIDE_TEXT || value.include?("\n")
  end

  def collection_path(**changes)
    helpers.tenant_records_path(@project, @model.identifier, **@query, **changes)
  end

  def member_path(record = @record, **changes)
    helpers.tenant_record_path(@project, @model.identifier, record, **@query, **changes)
  end

  def back_path = new? ? collection_path : collection_path(record: @record.id)
  def edit_path = helpers.edit_tenant_record_path(@project, @model.identifier, @record, **@query)
  def form_path = new? ? collection_path : member_path
  def cancel_path = new? ? collection_path : member_path
  def api_address_path = "/api/projects/#{@project.identifier}/#{@model.identifier}/#{@record.id}"
  def api_path = "GET #{api_address_path}"

  def tabs
    @tabs ||= [ *@relations.tabs, ({ key: HISTORY, title: t("record_page.history") } if @history) ].compact
  end

  def active_tab = tabs.find { |tab| tab[:key] == @tab } || tabs.first

  def history? = active_tab[:key] == HISTORY

  def history_read = @history_read ||= @history.call

  def tab_count(tab) = (history_read[:page]&.total&.nonzero? if tab[:key] == HISTORY && history?)

  # The Activity filtered by this record: the Project, Model and Record chips.
  def activity_path = helpers.tenant_audit_events_path(project: [ @project.id ], model: [ @model.id ], auditable_id: @record.id)

  def history_timeline
    HistoryTimeline.new(density: :full, **history_read, entry_class: @record.class, retry_url: member_path(tab: HISTORY),
      page_url: ->(number) { member_path(tab: HISTORY, history_page: (number if number > 1)) },
      link_data: { turbo_frame: RELATIONS_FRAME, turbo_action: "advance" })
  end

  def relation_search_url(relation)
    "#{relation[:url]}&#{{ view: "table", listing: @query }.to_query}"
  end

  def shortcuts
    [
      ({ keys: "E", label: t("record_panel.edit") } if show? && @can_update && helpers.single_keys?),
      ({ keys: "C", label: t("api_addresses.copy") } if !new? && helpers.single_keys? && helpers.api_address(api_address_path)),
      ({ keys: "⌘ S", label: t("record_panel.save") } unless show?),
      ({ keys: "↑ ↓", label: t("record_page.navigate") } unless new?),
      { keys: "Esc", label: t(@mode == :edit ? "record_page.discard" : "record_panel.back") }
    ].compact
  end
end
