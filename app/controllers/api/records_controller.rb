class Api::RecordsController < Api::BaseController
  include ActiveStorage::SetCurrent

  before_action :set_api_project
  before_action :set_published_model
  before_action :set_entry_class
  before_action :enforce_record_permission
  before_action :rate_limit_json_files, only: %i[ create update ]

  def index
    scope = filtered_records
    return if performed?

    page = paginated(scope)
    return if performed?

    records, meta = page
    rows = preload_scope(records).to_a
    links = linked_ids_by_record(rows)
    render_data(rows.map { |record| serialized_record(record, link_ids: links) }, meta: meta)
  end

  def show
    record = visible_record(:read)
    render_data(serialized_record(record))
  end

  def create
    @record = entry_class.new
    saved = persist_api_payload(create: true)
    return if performed?

    if saved
      render_data(serialized_record(@record), status: :created)
    else
      render_model_failure(@record)
    end
  end

  def update
    @record = visible_record(:update)
    saved = persist_api_payload(create: false)
    return if performed?

    if saved
      render_data(serialized_record(@record))
    else
      render_model_failure(@record)
    end
  end

  def destroy
    record = visible_record(:delete)
    if record.destroy
      head :no_content
    else
      render_model_failure(record)
    end
  end

  private
  def set_api_project
    @project = Organizations::Project.find_by!(identifier: params[:project_identifier])
    return if Current.api_user.permitted_project?(@project.identifier)

    render_forbidden
  end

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
    return if Current.api_user.allow?(
      @schema_model.identifier,
      Permission::ACTIONS.fetch(action_name),
      project: @project.identifier
    )

    render_forbidden
  end

  def entry_class = @entry_class

  def persist_api_payload(create:)
    payload = record_payload
    return false if performed?

    @record.persist_payload(
      payload,
      actor: Current.api_user,
      create:,
      relations: :strict,
      values: :json
    )
  end

  def record_payload
    data = require_data
    allowed = {}
    entry_class.catalog_rules.each do |rule|
      ident = rule[:identifier]
      next unless data.key?(ident) || relation_id_key?(data, rule)

      allowed[ident] = assigned_value(data, rule)
    end
    entry_class.link_rules.each do |rule|
      key = "#{rule[:identifier]}_ids"
      allowed[key] = Array(data[key]) if data.key?(key)
    end
    allowed
  end

  def relation_id_key?(data, rule)
    rule[:kind] == "relation" && data.key?("#{rule[:identifier]}_id")
  end

  def assigned_value(data, rule)
    ident = rule[:identifier]
    value = data.key?(ident) ? data[ident] : data["#{ident}_id"]
    return value unless rule[:kind] == "file"
    return if value.nil?
    return value.permit(:filename, :content_type, :data).to_h if value.respond_to?(:permit)

    value
  end

  def filtered_records
    scope = visible_scope(:read)
    if params.key?(:owned_by_id) && @schema_model.owned?
      unless Current.api_user.allow?(@schema_model.identifier, :read, project: @project.identifier, scope: :all)
        render_forbidden
        return scope
      end

      scope = scope.where(owned_by_id: params[:owned_by_id])
    end
    entry_class.relation_param_names.each do |column|
      next unless params.key?(column)

      scope = scope.where(column => params[column])
    end
    scope
  end

  def visible_record(action)
    preload_scope(visible_scope(action)).find(params[:id])
  end

  def visible_scope(action)
    entry_class.visible_to(Current.api_user, @schema_model, action:)
  end

  def preload_scope(scope)
    entry_class.with_catalog_includes.merge(scope)
  end

  def rate_limit_json_files
    return unless json_file_write?
    return render_rate_limited if rate_limit_exceeded?(:json_file, by: Current.api_user.id, to: JSON_FILE_LIMIT)

    api_rate_hit!(:json_file, by: Current.api_user.id)
  end

  def json_file_write?
    data = params[:data]
    return false unless data.respond_to?(:keys)

    (data.keys.map(&:to_s) & entry_class.file_param_names).any?
  end

  def linked_ids_by_record(records)
    map = Hash.new { |idents, ident| idents[ident] = Hash.new { |rows, id| rows[id] = [] } }
    return map if records.empty?

    entry_class.link_rules.each do |rule|
      columns = entry_class.junction_columns(rule)
      next if columns.empty?

      this_col, other_col = columns
      junction = Organizations::Model.find_by(id: rule[:junction_model_id])
      next unless junction&.publication_published?

      Organizations::Model::Entry.for(junction)
        .where(this_col => records.map(&:id))
        .pluck(this_col, other_col)
        .each { |record_id, other_id| map[rule[:identifier]][record_id] << other_id }
    end
    map
  end

  def serialized_record(record, link_ids: nil)
    data = {
      "id" => record.id,
      "created_at" => record.created_at.utc.iso8601,
      "updated_at" => record.updated_at.utc.iso8601
    }
    entry_class.catalog_rules.each do |rule|
      data.merge!(serialized_attribute(record, rule))
    end
    data["owned_by_id"] = record.owned_by_id if record.has_attribute?(:owned_by_id)
    entry_class.link_rules.each do |rule|
      key = "#{rule[:identifier]}_ids"
      data[key] = if link_ids
        link_ids[rule[:identifier]][record.id]
      else
        record.linked_ids(rule)
      end
    end
    data
  end

  def serialized_attribute(record, rule)
    ident = rule[:identifier]
    case rule[:kind]
    when "file"
      { ident => serialized_file(record.public_send(ident)) }
    when "decimal"
      value = record.read_attribute(rule[:column])
      { ident => decimal_string(value) }
    when "datetime"
      value = record.read_attribute(rule[:column])
      { ident => value&.utc&.iso8601 }
    when "date"
      value = record.read_attribute(rule[:column])
      { ident => value&.iso8601 }
    when "relation"
      { "#{ident}_id" => record.read_attribute(rule[:column]) }
    else
      { ident => record.read_attribute(rule[:column]) }
    end
  end

  def decimal_string(value)
    return unless value
    return value.to_s("F") if value.is_a?(BigDecimal)

    value.to_s
  end

  def serialized_file(attachment)
    return unless attachment.attached?

    {
      "filename" => attachment.filename.to_s,
      "content_type" => attachment.content_type,
      "byte_size" => attachment.byte_size,
      "url" => rails_blob_url(
        attachment,
        expires_in: Organizations::Model::Entry::FILE_URL_TTL,
        host: request.host,
        protocol: request.scheme
      )
    }
  end
end
