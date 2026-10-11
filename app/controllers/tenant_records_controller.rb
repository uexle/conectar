class TenantRecordsController < TenantController
  include Formable::Screen
  include Organizations::ProductScope

  before_action :set_published_model
  before_action :set_entry_class
  before_action :enforce_record_permission

  def index
    @listing = records_listing
  end

  def new
    new_record entry_class.new, create_path: collection_path, cancel_path: collection_path
  end

  def create
    @record = entry_class.new
    attrs, files, links = split_record_params
    persist_record(attrs, files, links, create: true)
    if @persisted
      if formable_modal_submission?
        @listing = records_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        redirect_to member_path(@record)
      end
    elsif formable_modal_submission?
      @formable = Formable::Form.new(@record, mode: :new, surface: :modal, create_path: collection_path)
      render partial: "formable/modal", status: :unprocessable_entity, locals: { formable: @formable }
    else
      new_record @record, create_path: collection_path, cancel_path: collection_path, status: :unprocessable_entity
    end
  end

  def show
    record = visible_record(:read)
    show_record record,
      edit_path: (member_edit_path(record) if permitted_records?(:update)),
      destroy_path: (member_path(record) if permitted_records?(:delete)),
      update_path: member_path(record)
  end

  def edit
    record = visible_record(:update)
    edit_record record, show_path: member_path(record), update_path: member_path(record)
  end

  def update
    @record = visible_record(:update)
    attrs, files, links = split_record_params
    persist_record(attrs, files, links, create: false)
    if @persisted
      if formable_modal_submission?
        @listing = records_listing
        render "formable/refresh_listing", formats: [ :turbo_stream ], locals: { listing: @listing }
      else
        redirect_to member_path(@record)
      end
    else
      edit_record @record,
        show_path: member_path(@record),
        update_path: member_path(@record),
        status: :unprocessable_entity
    end
  end

  def destroy
    record = visible_record(:delete)
    if record.destroy
      redirect_to collection_path
    else
      redirect_to member_path(record), alert: record.errors.full_messages
    end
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
  def set_published_model
    return if performed?

    @schema_model = @project.models.includes(:project, :model_attributes).find_by!(
      identifier: params[:model_identifier],
      publication_status: "published"
    )
  end

  def set_entry_class
    return if performed?

    @entry_class = Organizations::Model::Entry.for(@schema_model)
  end

  def enforce_record_permission
    return if performed?

    enforce_permission(@schema_model.identifier)
  end

  def entry_class = @entry_class

  def records_listing
    Formable::Table.for(
      visible_scope(:read),
      params,
      id: "tenant-records-#{@schema_model.identifier}",
      new_path: (new_tenant_record_path(@project, @schema_model.identifier) if permitted_records?(:create)),
      show_path: (->(record) { member_path(record) } if permitted_records?(:read)),
      edit_path: (->(record) { member_edit_path(record) } if permitted_records?(:update)),
      destroy_path: (->(record) { member_path(record) } if permitted_records?(:delete))
    )
  end

  def visible_record(action)
    scope = visible_scope(action)
    names = entry_class.reflect_on_all_associations(:belongs_to).map(&:name)
    scope = scope.includes(*names) if names.any?
    scope.with_attached_files.find(params[:id])
  end

  def visible_scope(action)
    entry_class.visible_to(current_tenant_user, @schema_model, action:)
  end

  def persist_record(attrs, files, links, create:)
    @persisted = false
    entry_class.transaction do
      saved = write_record(attrs, files, create:)
      saved = apply_links(links) if saved
      raise ActiveRecord::Rollback unless saved

      @persisted = saved
    end
  end

  def write_record(attrs, files, create:)
    @record.assign_attributes(attrs)
    assign_owner(@record) if create
    attach_files(files)
    @record.save
  end

  def attach_files(files)
    files.each do |name, upload|
      next if upload.blank?

      @record.public_send(name).attach(upload)
    end
  end

  def apply_links(links)
    links.all? { |rule, changes| persist_link_changes(rule, changes) }
  end

  def persist_link_changes(rule, changes)
    actor = current_tenant_user
    if changes.key?(:replace)
      return @record.replace_links!(rule, changes[:replace], actor:)
    end

    ok = true
    ok = @record.remove_links!(rule, changes[:remove], actor:) if ok && changes.key?(:remove)
    ok = @record.add_links!(rule, changes[:add], actor:) if ok && changes.key?(:add)
    ok
  end

  def split_record_params
    payload = record_payload
    files = {}
    entry_class.file_param_names.each do |name|
      files[name] = payload.delete(name) if payload.key?(name)
    end
    links = {}
    entry_class.link_rules.each do |rule|
      ident = rule[:identifier]
      ids_key = "#{ident}_ids"
      add_key = "#{ident}_add_ids"
      remove_key = "#{ident}_remove_ids"
      if entry_class.junction_has_extras?(rule)
        payload.delete(ids_key)
        payload.delete(add_key)
        payload.delete(remove_key)
        next
      end

      if payload.key?(ids_key)
        links[rule] = { replace: payload.delete(ids_key) }
      else
        changes = {}
        changes[:add] = payload.delete(add_key) if payload.key?(add_key)
        changes[:remove] = payload.delete(remove_key) if payload.key?(remove_key)
        links[rule] = changes if changes.any?
      end
    end
    [ filter_relation_params(payload), files, links ]
  end

  def record_payload
    return {}.with_indifferent_access if params[:record].blank?

    keys = (entry_class.scalar_param_names + entry_class.relation_param_names + entry_class.file_param_names).map(&:to_sym)
    entry_class.link_rules.each do |rule|
      ident = rule[:identifier]
      keys << { "#{ident}_ids": [], "#{ident}_add_ids": [], "#{ident}_remove_ids": [] }
    end
    params.expect(record: keys).to_h.with_indifferent_access
  end

  def filter_relation_params(attrs)
    entry_class.relation_param_names.each do |column|
      next unless attrs.key?(column)

      value = attrs[column]
      if value.blank?
        attrs[column] = nil
        next
      end

      rule = entry_class.catalog_rule_for(column)
      next unless rule

      attrs.delete(column) unless entry_class.allows_relation_id?(rule, value, actor: current_tenant_user, record: @record)
    end
    attrs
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

    @choice_record = visible_scope(:read).find(params[:record_id])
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
    source = @project.models.find_by!(identifier: params[:source_identifier], publication_status: "published")
    attribute = inverse_attribute(source)
    return head :not_found unless attribute

    @choice_record = visible_scope(:read).find(params[:record_id])
    @choice_target = source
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

    visible_scope(:update).find_by(id: params[:record_id])
  end

  def assign_owner(record)
    return unless @schema_model.owned?

    record.owned_by_id = current_tenant_user.id
  end

  def permitted_records?(action)
    current_tenant_user.allow?(@schema_model.identifier, action, project: @project.identifier, scope: :own)
  end

  def collection_path
    tenant_records_path(@project, @schema_model.identifier)
  end

  def member_path(record)
    tenant_record_path(@project, @schema_model.identifier, record)
  end

  def member_edit_path(record)
    edit_tenant_record_path(@project, @schema_model.identifier, record)
  end
end
