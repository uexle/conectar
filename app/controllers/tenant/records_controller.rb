class Tenant::RecordsController < TenantController
  include Organizations::ProductScope

  skip_before_action :set_product_project
  before_action :set_record_scope
  before_action :enforce_record_permission
  helper_method :listing_query, :colleagues, :record_relations, :record_abilities, :page_query, :relation_listing_query, :record_neighbors,
    :record_history

  HISTORY_PER = 25
  # The History tab of the panel: the latest events, without pages; the page has them all.
  HISTORY_LATEST = 5

  def index
    load_grid(params)
    load_panel
  end

  # The stack of who else has this grid open; the grid reloads it when someone arrives or leaves.
  def presence
    render partial: "presence", locals: { project: @project, schema_model: @schema_model, colleagues: colleagues }
  end

  def new
    @record = entry_class.new_with_defaults
  end

  def create
    @record = entry_class.new
    persist_from_params(create: true)
    if @persisted
      toast_created!
      redirect_to panel? ? collection_path(record: params[:continue].present? ? "new" : @record.id) : member_path(@record, **page_query.symbolize_keys)
    elsif panel?
      render_panel_form :new
    else
      render :new, status: :unprocessable_entity
    end
  end

  def show
    @record = visible_record(:read)
    remember_recent_record(@schema_model, @record)
  end

  def edit
    @record = visible_record(:update)
  end

  def update
    @record = visible_record(:update)
    return update_cell if params[:surface] == "cell"

    @page_title = @record.display_label unless panel?
    persist_from_params(create: false)
    if @persisted
      toast_updated!
      redirect_to panel? ? collection_path(record: @record.id) : member_path(@record, **page_query.symbolize_keys)
    elsif panel?
      render_panel_form :edit
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    record = visible_record(:delete)
    if record.discard(actor: current_tenant_user)
      toast_undo!(:deleted, restore_tenant_record_path(@project, @schema_model.identifier, record, **listing_query.symbolize_keys))
      redirect_to collection_path
    else
      toast_alert!(record.errors.full_messages)
      redirect_to panel? ? collection_path(record: record.id) : member_path(record, **page_query.symbolize_keys)
    end
  end

  # Undo of a delete: the same `delete` permission and scope, checked again now.
  def restore
    record = @record_scope.discarded_record(:delete, params[:id])
    if record.restore(actor: current_tenant_user)
      toast_notice!(:restored)
      redirect_to collection_path(record: record.id)
    else
      toast_alert!(record.errors.full_messages)
      redirect_to collection_path
    end
  end

  # One value for the selected records, in a column the grid edits in place: all or none, as the
  # cell saves it. A record that does not validate keeps the dialog open with its message. `panel`
  # is the record open beside the grid: it stays open (on delete, unless it went to the trash).
  def bulk_update
    column = DataGrid::Column.for_entry(entry_class, records: [], actor: current_tenant_user).find { |c| c.key == params[:column] }
    return head :unprocessable_entity unless column&.inline?
    return unless (records = bulk_records(entry_class.with_catalog_includes.merge(@record_scope.visible_scope(:update))))

    values = params.expect(record: [ column.key ])
    failed = bulk_transaction(records) { |record| record.persist_payload(values, actor: current_tenant_user, create: false, relations: :silent) }
    if failed
      render turbo_stream: turbo_stream.update(BulkBar::ERROR, bulk_failure(failed)), status: :unprocessable_entity
    else
      toast_notice!(t("tenant.records.bulk.updated", count: records.size))
      redirect_to collection_path(record: params[:panel].presence)
    end
  end

  # The selected records to the trash, all or none; the toast's Undo restores them all.
  def bulk_destroy
    return unless (records = bulk_records(@record_scope.visible_scope(:delete)))

    if (failed = bulk_transaction(records, in_turns: true) { |record| record.discard(actor: current_tenant_user) })
      toast_alert!(bulk_failure(failed))
    else
      toast_undo!(t("tenant.records.bulk.deleted", count: records.size),
        restore_bulk_tenant_records_path(@project, @schema_model.identifier, ids: records.map(&:id), **listing_query.symbolize_keys))
    end
    redirect_to collection_path(record: (params[:panel].presence if failed || records.none? { |record| record.id.to_s == params[:panel] }))
  end

  # Undo of a bulk delete: the same `delete` permission and scope as `restore`, for each record.
  def bulk_restore
    return unless (records = bulk_records(entry_class.discarded.visible_to(current_tenant_user, @schema_model, action: :delete)))

    if (failed = bulk_transaction(records, in_turns: true) { |record| record.restore(actor: current_tenant_user) })
      toast_alert!(bulk_failure(failed))
    else
      toast_notice!(t("tenant.records.bulk.restored", count: records.size))
    end
    redirect_to collection_path
  end

  def relation_choices
    @choice_mode = params[:mode].to_s.presence || "pick"
    case @choice_mode
    when "linked"
      load_linked_choices
    when "inverse"
      load_inverse_choices
    else
      load_pick_choices
    end
    return if performed?

    render layout: false
  end

  private
  # A value edited in the grid's cell: only that attribute, if the cell edits it in place; the
  # answer is the cell, with the value saved or the form open with the error.
  def update_cell
    column = DataGrid::Column.for_entry(entry_class, records: [ @record ], actor: current_tenant_user).find { |c| c.key == params[:column] }
    return head :unprocessable_entity unless column&.inline?

    persisted = @record.persist_payload(params.expect(record: [ column.key ]), actor: current_tenant_user, create: false, relations: :silent)
    error = (@record.errors[column.key] + @record.errors[column.rule[:identifier]] + @record.errors[:base]).first unless persisted
    cell = DataGrid::Cell.new(record: @record, column:, update_url: member_path(@record), error:, submitted: params.dig(:record, column.key))
    render turbo_stream: turbo_stream.replace_all(DataGrid::Cell.selector(@record, column), cell), status: persisted ? :ok : :unprocessable_entity
  end

  # `ids[]` of a bulk action, at most a page of them, all in `scope` (the action's): else nothing
  # changes, the answer is given here and this returns nil. The batch never widens `own`.
  def bulk_records(scope)
    ids = Array(params[:ids]).map(&:to_s).uniq
    if ids.empty? || ids.size > Formable::Page::DEFAULT_PER || !ids.all? { |id| id.match?(/\A\d+\z/) }
      head :unprocessable_entity
      return
    end

    records = scope.where(id: ids).to_a
    return records if records.size == ids.size

    toast_alert!(t("tenant.records.bulk.not_found"))
    redirect_to collection_path
    nil
  end

  # Runs the block on each record in one transaction; a record it refuses rolls all back and is
  # returned. With `in_turns:` the refused get another turn while a turn moves on, so records that
  # point at each other go to the trash and come back in the order of their relations. The batch is
  # one history operation: one event per record it touches, items and link ends alike.
  def bulk_transaction(records, in_turns: false)
    failed = nil
    entry_class.transaction do
      Organizations::Model::Entry::History.operation do
        pending = records
        loop do
          refused = if in_turns
            pending.reject do |record|
              record.errors.clear
              yield(record)
            end
          else
            [ pending.find { |record| !yield(record) } ].compact
          end
          failed = refused.first
          break if refused.empty? || !in_turns || refused.size == pending.size

          pending = refused
        end
        raise ActiveRecord::Rollback if failed
      end
    end
    failed
  end

  def bulk_failure(record)
    t("tenant.records.bulk.failed", id: record.id, message: record.errors.full_messages.to_sentence)
  end

  # The grid of the list: the page of records and its columns, by the query of the list.
  def load_grid(query)
    @listing = Formable::Listing.for(@record_scope.visible_scope(:read).with_attached_files, query)
    @columns = DataGrid::Column.for_entry(entry_class, records: @listing.records, actor: current_tenant_user)
    @new_path = (collection_path(record: "new") if permitted_records?(:create))
    @updatable_ids = updatable_ids(@listing.records)
    @bulk_actions = { update: permitted_records?(:update), delete: permitted_records?(:delete) }
  end

  # The records of the page the person may edit: their cells edit in place.
  def updatable_ids(records)
    return Set.new unless permitted_records?(:update)

    @record_scope.visible_scope(:update).where(id: records.map(&:id)).pluck(:id).to_set
  end

  # `?record=` opens the panel beside the grid: an id (read, `edit=1` to edit), or `new`.
  def load_panel
    key = params[:record]
    return unless key.is_a?(String)

    if key == "new"
      @panel = { record: entry_class.new_with_defaults, mode: :new } if permitted_records?(:create)
    elsif (record = key.match?(/\A\d+\z/) && @record_scope.visible_scope(:read).find_by(id: key))
      remember_recent_record(@schema_model, record)
      abilities = record_abilities(record)
      @panel = { record:, mode: params[:edit].present? && abilities[:can_update] ? :edit : :show, tab: params[:tab],
                 history: record_history(record, latest: true), **abilities }
    else
      @panel = { record: nil, mode: :missing }
    end
  end

  # A form sent from the panel that did not save: the list again, the form with the errors beside
  # the fields.
  def render_panel_form(mode)
    load_grid(ActionController::Parameters.new(listing_query))
    @panel = { record: @record, mode: }
    render :index, status: :unprocessable_entity
  end

  def panel? = params[:surface] == "panel"

  # What the person may do to the record shown: each action with its own scope.
  def record_abilities(record)
    {
      can_update: permitted_records?(:update) && @record_scope.visible_scope(:update).exists?(record.id),
      can_delete: permitted_records?(:delete) && @record_scope.visible_scope(:delete).exists?(record.id)
    }
  end

  def record_relations(record)
    RecordPanel::Relations.new(record, project: @project, model: @schema_model, actor: current_tenant_user)
  end

  # The History tab of the record page (a page of 25) and of the panel (`latest:`, the 5 newest), only
  # with `audit:read`. The trail is read when the tab is the one shown (RecordPage and RecordPanel call
  # it), through RecordHistory and nothing else: the events with the names of their people and the
  # labels of their links, each in one query, or `error:`.
  def record_history(record, latest: false)
    return unless current_tenant_user.allow?("audit", :read)

    lambda do
      trail = Organizations::RecordHistory.new(current_tenant_user).for_record(@schema_model, record.id)
      if latest
        events = trail.limit(HISTORY_LATEST).to_a
      else
        page = Formable::Page.new(trail, page: params[:history_page], per: HISTORY_PER)
        events = page.records.to_a
      end
      { events:, page:, people: helpers.record_history_people(events), links: helpers.record_history_links(events) }.compact
    rescue ActiveRecord::StatementInvalid
      { error: true }
    end
  end

  def page_query = navigation_query(ActionController::Parameters.new(listing_query))

  # Relation search uses its own q. The surrounding grid's query belongs to links back into it.
  def relation_listing_query
    navigation_query(params[:listing]) if params[:listing].is_a?(ActionController::Parameters)
  end

  def navigation_query(query)
    query.permit(:q, :filter, :sort, :dir, filter: {}).to_h
  end

  # Find adjacent ids in the visible query in SQLite. The outer filter must
  # happen after the window functions so a record outside the query has neither neighbor.
  def record_neighbors
    catalog = entry_class.listing_catalog
    scope = catalog.apply(@record_scope.visible_scope(:read), **page_query.symbolize_keys)
    table = entry_class.arel_table
    window = Arel::Nodes::Window.new.order(*scope.order_values)
    neighbors = { "LAG" => "previous_id", "LEAD" => "next_id" }.map do |function, name|
      Arel::Nodes::NamedFunction.new(function, [ table[:id] ]).over(window).as(name)
    end
    ranked = scope.except(:order, :includes).select(table[:id], *neighbors)
    adjacent = Arel::SelectManager.new(ranked.arel.as("ranked_records"))
      .project(Arel.sql("previous_id"), Arel.sql("next_id"))
      .where(Arel::Table.new("ranked_records")[:id].eq(@record.id))
    entry_class.connection.select_rows(adjacent).first || [ nil, nil ]
  end

  def colleagues = Organizations::Presence.colleagues_of(current_tenant_user, @schema_model)

  # The query of the list (search, filters, sort, page) travels with the panel so closing it or
  # saving lands on the same view. On a form post `record` is the payload, not the panel.
  def listing_query
    request.query_parameters.slice("q", "filter", "sort", "dir", "page")
  end

  def set_record_scope
    @record_scope = Organizations::RecordScope.new(
      current_tenant_user,
      project_identifier: params[:project_identifier],
      model_identifier: params[:model_identifier]
    )
    @project = @record_scope.project
    return render "forbidden", status: :forbidden unless @record_scope.permitted_project?

    @schema_model = @record_scope.schema_model
  end

  def enforce_record_permission
    enforce_permission(@schema_model.identifier)
  end

  def entry_class = @record_scope.entry_class

  def visible_record(action)
    @record_scope.visible_record(action, params[:id])
  end

  def persist_from_params(create:)
    @persisted = @record.persist_payload(
      record_payload,
      actor: current_tenant_user,
      create:,
      relations: :silent
    )
  end

  def record_payload
    return link_changes.with_indifferent_access if params[:record].blank?

    keys = (entry_class.scalar_param_names + entry_class.relation_param_names + entry_class.file_param_names).map(&:to_sym)
    entry_class.link_rules.each do |rule|
      ident = rule[:identifier]
      keys << { "#{ident}_ids": [], "#{ident}_add_ids": [], "#{ident}_remove_ids": [] }
    end
    params.expect(record: keys).to_h.merge(link_changes).with_indifferent_access
  end

  # An N:N combobox sends the ids chosen (`record_links`) and the ids the form showed
  # (`record_links_shown`). Only the difference is added or removed, so links the form did not load
  # stay.
  def link_changes
    entry_class.link_rules.each_with_object({}) do |rule, changes|
      ident = rule[:identifier]
      chosen = params.dig(:record_links, ident)
      next unless chosen.is_a?(Array)

      chosen = chosen.compact_blank
      shown = Array(params.dig(:record_links_shown, ident)).compact_blank
      changes["#{ident}_add_ids"] = chosen - shown
      changes["#{ident}_remove_ids"] = shown - chosen
    end
  end

  def load_pick_choices
    @choice_rule = pick_rule
    return head :not_found unless @choice_rule

    @choice_record = choice_owner_record
    @choices = entry_class.search_choices(
      @choice_rule,
      actor: current_tenant_user,
      record: @choice_record || entry_class.new,
      q: params[:q],
      exclude_ids: Array(params[:exclude_ids]),
      limit: Organizations::Model::Entry::CHOICE_LIMIT
    )
  end

  def load_linked_choices
    @choice_rule = pick_rule
    return head :not_found unless @choice_rule

    @choice_record = @record_scope.visible_scope(:read).find(params[:record_id])
    @choice_target = entry_class.link_target_model(@choice_rule)
    @choices = entry_class.linked_choices(
      @choice_rule,
      actor: current_tenant_user,
      record: @choice_record,
      q: params[:q],
      limit: Organizations::Model::Entry::CHOICE_LIMIT
    )
  end

  def load_inverse_choices
    source = @project.models.live.find_by!(identifier: params[:source_identifier])
    attribute = inverse_attribute(source)
    return head :not_found unless attribute

    @choice_record = @record_scope.visible_scope(:read).find(params[:record_id])
    @choice_target = source
    @choice_parent_column = attribute.column_name
    @choices = Organizations::Model::Entry.inverse_choices(
      source,
      attribute.column_name,
      actor: current_tenant_user,
      record: @choice_record,
      q: params[:q],
      limit: Organizations::Model::Entry::CHOICE_LIMIT
    )
  end

  def pick_rule
    ident = params[:attribute].to_s
    entry_class.catalog_rule_for(ident) || entry_class.link_rules.find { |rule| rule[:identifier] == ident }
  end

  def inverse_attribute(source)
    column = params[:column].to_s
    return if column.blank?

    Organizations::ModelAttribute.where(
      model_id: source.id,
      kind: "relation",
      related_model_id: @schema_model.id
    ).where.not(applied_at: nil).find do |attribute|
      attribute.column_name == column &&
        Organizations::Model::Entry::RELATION_CARDINALITIES.include?(attribute.cardinality)
    end
  end

  def choice_owner_record
    return if params[:record_id].blank?

    @record_scope.visible_scope(:update).find_by(id: params[:record_id])
  end

  def permitted_records?(action)
    current_tenant_user.allow?(@schema_model.identifier, action, project: @project.identifier, scope: :own)
  end

  def collection_path(**changes)
    tenant_records_path(@project, @schema_model.identifier, **listing_query.symbolize_keys, **changes)
  end

  def member_path(record, **query)
    tenant_record_path(@project, @schema_model.identifier, record, **query)
  end
end
