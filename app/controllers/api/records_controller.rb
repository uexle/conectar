class Api::RecordsController < Api::BaseController
  include ActiveStorage::SetCurrent

  before_action :set_record_scope
  before_action :enforce_record_permission
  limit_rate :api_json_file, only: %i[ create update ], if: :json_file_write?, by: -> { Current.api_user.id },
    with: :render_rate_limited

  def index
    scope = filtered_records
    return if performed?

    scope = queried_records(scope)
    return if performed?

    page = paginated(scope)
    return if performed?

    records, meta = page
    rows = entry_class.with_catalog_includes.merge(records).to_a
    render_data(serializer.collection(rows), meta: meta)
  end

  def show
    record = visible_record(:read)
    render_data(serializer.record(record))
  end

  def create
    @record = entry_class.new
    saved = persist_api_payload(create: true)
    if saved
      render_data(serializer.record(@record), status: :created)
    else
      render_model_failure(@record)
    end
  end

  def update
    @record = visible_record(:update)
    saved = persist_api_payload(create: false)
    if saved
      render_data(serializer.record(@record))
    else
      render_model_failure(@record)
    end
  end

  def destroy
    record = visible_record(:delete)
    if record.discard(actor: Current.api_user)
      head :no_content
    else
      render_model_failure(record)
    end
  end

  private
  def set_record_scope
    @record_scope = Organizations::RecordScope.new(
      Current.api_user,
      project_identifier: params[:project_identifier],
      model_identifier: params[:model_identifier]
    )
    @project = @record_scope.project
    return render_forbidden unless @record_scope.permitted_project?

    @schema_model = @record_scope.schema_model
  end

  def enforce_record_permission
    return if Current.api_user.allow?(
      @schema_model.identifier,
      Permission::ACTIONS.fetch(action_name),
      project: @project.identifier
    )

    render_forbidden
  end

  def entry_class = @record_scope.entry_class

  def serializer
    Organizations::Model::Entry::Serializer.new(
      entry_class,
      url_options: { host: request.host, port: request.optional_port, protocol: request.scheme }
    )
  end

  def persist_api_payload(create:)
    @record.persist_payload(
      record_payload,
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
    scope = @record_scope.visible_scope(:read)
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

  # The grid's query (q, filter, sort, dir) over what the person reads; what the grid ignores is a 422 here.
  def queried_records(scope)
    query = %i[ q filter sort dir ].index_with { |name| params[name] }
    catalog = entry_class.listing_catalog
    errors = catalog.query_errors(**query)
    return catalog.apply(scope, **query) if errors.empty?

    fields = errors.to_h do |parameter, (error, accepted)|
      [ parameter, [ I18n.t("api.errors.query.#{error}", values: accepted.to_a.join(", ")) ] ]
    end
    render_api_error(status: :unprocessable_content, code: "validation", fields:,
                     messages: fields.flat_map { |parameter, texts| texts.map { |text| "#{parameter} #{text}" } })
  end

  def visible_record(action)
    @record_scope.visible_record(action, params[:id])
  end

  def json_file_write?
    data = params[:data]
    return false unless data.respond_to?(:keys)

    (data.keys.map(&:to_s) & entry_class.file_param_names).any?
  end
end
