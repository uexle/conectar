# The project API as one person sees it (behavior.md § API gerada): the published models they can
# use, the operations each allows them, the fields with their read and write formats, and example
# request and response bodies. One source for the tenant reference (#516) and the OpenAPI of V1.x.
# The fields repeat the discovery (`GET /api/projects/{identifier}`); the response examples are
# `Entry::Serializer#record` over an in-memory example entry, so they cannot drift from the real JSON.
# Building it only reads: no row, blob or attachment is written.
class Api::Description
  OPERATIONS = [
    { "name" => "list", "method" => "GET", "item" => false, "action" => "read", "status" => 200 },
    { "name" => "show", "method" => "GET", "item" => true, "action" => "read", "status" => 200 },
    { "name" => "create", "method" => "POST", "item" => false, "action" => "create", "status" => 201 },
    { "name" => "update", "method" => "PATCH", "item" => true, "action" => "update", "status" => 200 },
    { "name" => "delete", "method" => "DELETE", "item" => true, "action" => "delete", "status" => 204 }
  ].freeze
  PER_PAGE = 25

  EXAMPLE_ID = 1
  EXAMPLE_TIME = Time.utc(2026, 1, 15, 12, 0, 0)
  # Never a real blob: the signed URL of the example points nowhere.
  EXAMPLE_BLOB_ID = 0
  EXAMPLE_FILE = { "filename" => "example.pdf", "content_type" => "application/pdf", "byte_size" => 1024 }.freeze

  def initialize(project, user, url_options:)
    @project = project
    @user = user
    @url_options = url_options
  end

  # Whether the person may call the API at all; the models stay described without it.
  def api? = user.allow?(:api, :read, project: "*")

  def models
    @models ||= user.permitted_project?(project.identifier) ? published_models.filter_map { |model| describe(model) } : []
  end

  private
  attr_reader :project, :user, :url_options

  def published_models
    project.models
      .live
      .includes(model_attributes: [ :related_model, :junction_model ], unique_keys: { members: :model_attribute })
      .order(:identifier)
  end

  def describe(model)
    operations = OPERATIONS.select { |operation| user.allow?(model.identifier, operation["action"], project: project.identifier) }
    return if operations.empty?

    entry_class = Organizations::Model::Entry.for(model)
    item = Organizations::Model::Entry::Serializer.new(entry_class, url_options:).record(example_entry(entry_class))
    body = { "data" => request_data(entry_class) }
    {
      "identifier" => model.identifier,
      "name" => model.name,
      "owned" => model.owned?,
      "junction" => model.junction?,
      "attributes" => model.model_attributes.filter_map { |attribute| describe_attribute(attribute) },
      "unique_keys" => model.unique_keys.select(&:applied?).map { |key| { "attributes" => key.members.map { |member| member.model_attribute.identifier } } },
      "operations" => operations.map { |operation| describe_operation(operation, model, item, body) }
    }
  end

  # The discovery fields, plus the keys and formats the API reads and writes for each one.
  def describe_attribute(attribute)
    return if attribute.applied_at.blank?

    {
      "identifier" => attribute.identifier,
      "name" => attribute.name,
      "kind" => attribute.kind,
      "required" => attribute.applied_required?,
      "unique" => attribute.applied_unique?,
      "enum_values" => attribute.enum_value_names.presence,
      "cardinality" => attribute.applied_cardinality,
      "related_identifier" => attribute.related_model&.identifier,
      "junction_identifier" => attribute.junction_model&.identifier
    }.merge(formats(attribute))
  end

  # Keys as Entry::Serializer writes them and Api::RecordsController#record_payload reads them.
  def formats(attribute)
    ident = attribute.identifier
    case attribute.kind
    when "decimal"
      { "read" => { "key" => ident, "format" => "decimal_string" }, "write" => { "keys" => [ ident ], "formats" => %w[ decimal_string number ] } }
    when "file"
      {
        "read" => { "key" => ident, "format" => "file", "fields" => %w[ filename content_type byte_size url ], "url_expires_in" => Organizations::Model::Entry::FILE_URL_TTL.to_i },
        "write" => { "keys" => [ ident ], "formats" => %w[ file_upload ], "fields" => %w[ filename content_type data ], "data" => "base64" }
      }
    when "relation"
      if attribute.applied_cardinality == "n_to_n"
        { "read" => { "key" => "#{ident}_ids", "format" => "id_array" }, "write" => { "keys" => [ "#{ident}_ids" ], "formats" => %w[ id_array ] } }
      else
        { "read" => { "key" => "#{ident}_id", "format" => "id" }, "write" => { "keys" => [ ident, "#{ident}_id" ], "formats" => %w[ id ] } }
      end
    else
      format = { "datetime" => "date_time", "enumeration" => "enum" }.fetch(attribute.kind, attribute.kind)
      { "read" => { "key" => ident, "format" => format }, "write" => { "keys" => [ ident ], "formats" => [ format ] } }
    end
  end

  def describe_operation(operation, model, item, body)
    path = "/api/projects/#{project.identifier}/#{model.identifier}"
    path += "/{id}" if operation["item"]
    response = case operation["name"]
    when "list" then { "data" => [ item ], "meta" => { "page" => 1, "per_page" => PER_PAGE, "total" => 1 } }
    when "delete" then nil
    else { "data" => item }
    end
    {
      "name" => operation["name"],
      "method" => operation["method"],
      "path" => path,
      "action" => operation["action"],
      "status" => operation["status"],
      "request" => (body if operation["name"].in?(%w[ create update ])),
      "response" => response
    }
  end

  # A record of the catalog class held in memory: one deterministic value per kind, a file attached
  # to a blob that is never saved, and fixed N:N ids.
  def example_entry(entry_class)
    entry = entry_class.new(id: EXAMPLE_ID, created_at: EXAMPLE_TIME, updated_at: EXAMPLE_TIME)
    entry.owned_by_id = EXAMPLE_ID if entry.has_attribute?(:owned_by_id)
    entry_class.catalog_rules.each do |rule|
      if rule[:kind] == "file"
        entry.association(:"#{rule[:identifier]}_attachment").target = example_attachment(entry, rule[:identifier])
      else
        entry[rule[:column]] = example_value(rule)
      end
    end
    entry.define_singleton_method(:linked_ids) { |_rule| [ EXAMPLE_ID ] }
    entry
  end

  def example_value(rule)
    case rule[:kind]
    when "text" then "Example"
    when "integer", "relation" then EXAMPLE_ID
    when "decimal" then BigDecimal("19.9")
    when "boolean" then true
    when "date" then EXAMPLE_TIME.to_date
    when "datetime" then EXAMPLE_TIME
    when "enumeration" then rule[:enum_values].first
    end
  end

  def example_attachment(entry, name)
    blob = ActiveStorage::Blob.instantiate(
      "id" => EXAMPLE_BLOB_ID, "key" => "example", "checksum" => "", "service_name" => ActiveStorage::Blob.service.name.to_s,
      **EXAMPLE_FILE, "created_at" => EXAMPLE_TIME
    )
    ActiveStorage::Attachment.instantiate("id" => EXAMPLE_BLOB_ID, "name" => name, "record_type" => entry.class.name, "blob_id" => EXAMPLE_BLOB_ID)
      .tap { |attachment| attachment.association(:blob).target = blob }
  end

  # The body of a create or update: every writable key with a value its kind's `cast_json` accepts.
  def request_data(entry_class)
    data = entry_class.catalog_rules.to_h do |rule|
      if rule[:kind] == "file"
        [ rule[:identifier], EXAMPLE_FILE.slice("filename", "content_type").merge("data" => Base64.strict_encode64("%PDF-1.4")) ]
      elsif rule[:kind] == "relation"
        [ "#{rule[:identifier]}_id", EXAMPLE_ID ]
      else
        [ rule[:identifier], example_json(rule) ]
      end
    end
    entry_class.link_rules.each { |rule| data["#{rule[:identifier]}_ids"] = [ EXAMPLE_ID ] }
    data
  end

  def example_json(rule)
    value = example_value(rule)
    case rule[:kind]
    when "decimal" then value.to_s("F")
    when "date", "datetime" then value.iso8601
    else value
    end
  end
end
