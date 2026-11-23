# The API guide's content (docs/product/behavior.md § API gerada): the Começo and Registros sections,
# the request examples in curl / JS / Python with Bearer or Basic, the responses by status code and
# the fields of each records call. One source: the public guide (/docs) shows it over a fictional
# project; the tenant reference (#516) builds it over one model of an Api::Description (`model:`),
# with the real origin, identifiers, operations, fields and example bodies. The prose lives in
# config/locales (docs.sections.*, docs.notes.*, docs.fields.*, docs.types.*, docs.rules.*).
class Api::Guide
  GROUPS = {
    "start" => %w[token authentication envelope pagination errors rate-limit],
    "records" => %w[records-list records-show records-create records-update records-delete]
  }.freeze
  SECTIONS = GROUPS.values.flatten.freeze
  LANGUAGES = { "curl" => "curl", "js" => "JS", "python" => "Python" }.freeze
  SCHEMES = { "bearer" => "Bearer", "basic" => "Basic" }.freeze

  SYSTEM_FIELDS = %w[id created_at updated_at].freeze
  WRITE_FIELDS = %w[codigo cliente_id status total entregar_ate].freeze
  # The fictional table's query: [key, name, values] per attribute that filters, and the sort keys.
  FILTERS = [ [ "status", "Status", %w[em_aberto pago enviado entregue cancelado] ] ].freeze
  SORTS = %w[id codigo cliente_id status total entregar_ate].freeze

  Section = Data.define(:id, :http_method, :path, :body, :responses, :fields) do
    def i18n_key = id.underscore

    def group = GROUPS.find { |_, ids| ids.include?(id) }.first

    # A section with an example request (the others only show responses).
    def request? = !path.nil?

    # Getting a token is the only call without a credential.
    def authenticated? = request? && id != "token"

    # Listed with its method badge in the navigation: a call of its own, not a topic.
    def route? = id == "token" || group == "records"
  end

  # body is "" when the response has none (204).
  Response = Data.define(:code, :label, :body, :note) do
    def tone = code < 300 ? :success : :warning
  end

  # A key of the record (or a query parameter) with its type and rule, from docs.fields.
  Field = Data.define(:key, :type, :rule)

  # The section of each operation of a described model (Api::Description::OPERATIONS).
  OPERATION_SECTIONS = GROUPS["records"].index_by { |id| id.delete_prefix("records-") }.freeze

  attr_reader :table_name, :schemes

  # model: one entry of Api::Description#models (string keys); schemes: the ones the environment allows.
  def initialize(origin:, project: "loja", table: "pedidos", model: nil, schemes: SCHEMES.keys)
    @origin = origin
    @model = model
    @schemes = schemes
    @base = "/api/projects/#{project}/#{model ? model["identifier"] : table}"
    @table_name = model ? model["name"] : I18n.t("docs.show.table")
  end

  def sections = SECTIONS.filter_map { |id| section(id) if available?(id) }

  # Over a model, the records sections are only the operations the person may call.
  def available?(id)
    return false unless SECTIONS.include?(id)

    @model.nil? || GROUPS["start"].include?(id) || operation(id).present?
  end

  def section(id)
    return model_section(id, operation(id)) if @model && GROUPS["records"].include?(id)

    case id
    when "token"
      build(id, "POST", "/api/tokens", body: { email: "ana@example.com", password: "••••••••" },
            responses: [ [ 200, { data: { token: "eyJhbGciOiJIUzI1NiJ9…", token_type: "Bearer", expires_in: 3600 } } ], error(401), error(429) ])
    when "authentication"
      build(id, "GET", @base, responses: [ [ 200, list ], error(400), error(401), error(403) ])
    when "envelope"
      build(id, responses: [ [ 200, list, :list ], [ 200, { data: @model ? example_item : { id: 1042, codigo: "PED-1042" } }, :item ] ])
    when "pagination"
      build(id, "GET", "#{@base}?page=#{list[:meta][:page]}&per_page=25", responses: [ [ 200, list ], error(401) ])
    when "errors"
      build(id, responses: [ 422, 401, 403, 404, 409, 413, 415, 429 ].map { |status| error(status) })
    when "rate-limit"
      build(id, responses: [ error(429) ])
    when "records-list"
      build(id, "GET", "#{@base}?q=PED&filter[status][]=enviado&sort=entregar_ate&dir=desc&page=2",
            responses: [ [ 200, list ], error(422, :query), error(401), error(403), error(429) ],
            fields: query_fields(FILTERS, SORTS) + fields(SYSTEM_FIELDS, WRITE_FIELDS, %w[nota_fiscal]))
    when "records-show"
      build(id, "GET", "#{@base}/1042", responses: [ [ 200, { data: record } ], error(404), error(401), error(403) ],
            fields: fields(SYSTEM_FIELDS, WRITE_FIELDS, %w[nota_fiscal]))
    when "records-create"
      build(id, "POST", @base, body: { data: new_record },
            responses: [ [ 201, { data: { id: 3913, created_at: "2026-10-30T10:02:11Z", updated_at: "2026-10-30T10:02:11Z", **new_record } } ],
                         error(422), error(409), error(403) ],
            fields: fields(WRITE_FIELDS, %w[nota_fiscal_write]))
    when "records-update"
      build(id, "PATCH", "#{@base}/1042", body: { data: { status: "pago" } },
            responses: [ [ 200, { data: record.merge(status: "pago", updated_at: "2026-10-30T10:05:47Z") } ], error(422), error(404), error(409) ],
            fields: fields(WRITE_FIELDS, %w[nota_fiscal_write]))
    when "records-delete"
      build(id, "DELETE", "#{@base}/1042", responses: [ [ 204, nil ], error(404), error(403), error(409, :restrict_dependent) ])
    else
      raise ArgumentError, "unknown section #{id.inspect}"
    end
  end

  # [{ match: { "auth" => "bearer", "lang" => "curl" }, code: "curl ..." }], Bearer first; without
  # a credential (getting a token) only the language varies.
  def request_variants(section)
    schemes = section.authenticated? ? @schemes : [ nil ]
    schemes.product(LANGUAGES.keys).map do |scheme, language|
      match = { "lang" => language }
      match["auth"] = scheme if scheme
      { match: match, code: request(section, language, scheme) }
    end
  end

  def response_variants(section)
    section.responses.each_with_index.map do |response, index|
      { match: { "status" => index.to_s }, code: response.body, note: response.note }
    end
  end

  private

  def operation(id)
    @model && @model["operations"].find { |operation| OPERATION_SECTIONS[operation["name"]] == id }
  end

  # The same calls and codes as the public sections, with the description's paths and bodies.
  def model_section(id, operation)
    raise ArgumentError, "section #{id.inspect} is not an operation of #{@model["identifier"]}" unless operation

    path = operation["path"].sub("{id}", Api::Description::EXAMPLE_ID.to_s)
    success = [ operation["status"], operation["response"] ]
    conflict = conflict_field ? [ error(409) ] : []
    case operation["name"]
    when "list"
      build(id, "GET", "#{path}?#{list_query}", responses: [ success, error(422, :query), error(401), error(403), error(429) ], fields: read_fields(query: true))
    when "show"
      build(id, "GET", path, responses: [ success, error(404), error(401), error(403) ], fields: read_fields)
    when "create"
      build(id, "POST", path, body: operation["request"], responses: [ success, error(422), *conflict, error(403) ], fields: write_fields)
    when "update"
      build(id, "PATCH", path, body: operation["request"], responses: [ success, error(422), error(404), *conflict ], fields: write_fields)
    when "delete"
      build(id, "DELETE", path, responses: [ success, error(404), error(403), error(409, :restrict_dependent) ])
    end
  end

  # The record as the API reads it: an operation's example, else only what every record has.
  def example_item
    response = @model["operations"].filter_map { |operation| operation["response"] }.first
    return { "id" => Api::Description::EXAMPLE_ID } unless response

    response["data"].is_a?(Array) ? response["data"].first : response["data"]
  end

  def attributes = @model["attributes"]

  def read_fields(query: false)
    system = SYSTEM_FIELDS + (@model["owned"] ? %w[owned_by_id] : [])
    (query ? query_fields(model_filters, model_sorts) : []) + fields(system) + attributes.map do |attribute|
      read = attribute["read"]
      Field.new(key: read["key"], type: type(read["format"], attribute), rule: rule(attribute, file: (:read if read["format"] == "file")))
    end
  end

  # page, per_page and the grid's query (Formable::Catalog): q, one filter[key][] per attribute that
  # filters, sort with its keys and dir.
  def query_fields(filters, sorts)
    filter = filters.map do |key, name, values|
      Field.new(key: "filter[#{key}][]", type: I18n.t("docs.fields.filter.type"), rule: I18n.t("docs.fields.filter.rule", name:, values: values.join(", ")))
    end
    sort = Field.new(key: "sort", type: I18n.t("docs.fields.sort.type"), rule: I18n.t("docs.fields.sort.rule", keys: sorts.join(", ")))
    [ *fields(%w[page per_page q]), *filter, sort, *fields(%w[dir]) ]
  end

  # As Entry::Schema builds the model's catalog: enumerations and booleans filter, enumerations first.
  def model_filters
    attributes.partition { |attribute| attribute["kind"] == "enumeration" }.flatten(1).filter_map do |attribute|
      values = attribute_kind(attribute).filter_values(enum_values: attribute["enum_values"].to_a)
      [ attribute["read"]["key"], attribute["name"], values ] if values
    end
  end

  # id, the scalars and the N:1 and 1:1 relations sort.
  def model_sorts
    scalars = attributes.select { |attribute| attribute_kind(attribute).scalar? }
    relations = attributes.select { |attribute| attribute["kind"] == "relation" && attribute["cardinality"] != "n_to_n" }
    [ "id", *(scalars + relations).map { |attribute| attribute["read"]["key"] } ]
  end

  # The list example filters by the first attribute that filters, when there is one.
  def list_query
    key, _, values = model_filters.first
    key ? "filter[#{key}][]=#{ERB::Util.url_encode(values.first)}&page=1" : "page=1"
  end

  def attribute_kind(attribute) = Organizations::AttributeKind.fetch(attribute["kind"])

  def write_fields
    attributes.flat_map do |attribute|
      write = attribute["write"]
      type = write["formats"].map { |format| type(format, attribute) }.to_sentence(two_words_connector: I18n.t("docs.types.or"), last_word_connector: I18n.t("docs.types.or"))
      write["keys"].map { |key| Field.new(key:, type:, rule: rule(attribute, file: (:write if attribute["kind"] == "file"))) }
    end
  end

  def type(format, attribute) = I18n.t("docs.types.#{format}", table: attribute["related_identifier"])

  # Field name · required · unique · enumeration values · target table · how the file goes.
  def rule(attribute, file: nil)
    parts = [ attribute["name"] ]
    parts << I18n.t("docs.rules.required") if attribute["required"]
    parts << I18n.t("docs.rules.unique") if attribute["unique"]
    parts << attribute["enum_values"].join(", ") if attribute["enum_values"].present?
    parts << I18n.t("docs.rules.relation", table: attribute["related_identifier"]) if attribute["related_identifier"]
    parts << I18n.t("docs.rules.file_read", minutes: attribute.dig("read", "url_expires_in").to_i / 60) if file == :read
    parts << I18n.t("docs.rules.file_write") if file == :write
    "#{parts.join(" · ")}."
  end

  # [key, label, error]: the first required field, as the record reports it when blank.
  def validation_field
    attribute = attributes.find { |each| each["required"] && each["cardinality"] != "n_to_n" }
    [ attribute["read"]["key"], attribute["name"], :blank ] if attribute
  end

  # The first unique field, else the first applied unique key (a base error naming its fields).
  def conflict_field
    if (attribute = attributes.find { |each| each["unique"] })
      [ attribute["read"]["key"], attribute["name"], :taken ]
    elsif (key = @model["unique_keys"].first)
      names = attributes.index_by { |each| each["identifier"] }
      [ :base, key["attributes"].map { |identifier| names.dig(identifier, "name") || identifier }.to_sentence, :key_taken ]
    end
  end

  def build(id, http_method = nil, path = nil, body: nil, responses:, fields: [])
    key = id.underscore
    responses = responses.map do |code, payload, variant|
      label = variant ? I18n.t("docs.sections.#{key}.#{variant}") : code.to_s
      note = I18n.t("docs.sections.#{key}.notes.#{variant || code}", default: :"docs.notes.#{code}")
      Response.new(code:, label:, body: payload.nil? ? "" : JSON.pretty_generate(payload), note:)
    end
    Section.new(id:, http_method:, path:, body:, responses:, fields:)
  end

  # nota_fiscal_write: the same key, written as filename, content_type and data in base64.
  def fields(*names)
    names.flatten.map do |name|
      Field.new(key: name.delete_suffix("_write"), type: I18n.t("docs.fields.#{name}.type"), rule: I18n.t("docs.fields.#{name}.rule"))
    end
  end

  def list
    return { data: [ example_item ], meta: { page: 1, per_page: Api::Description::PER_PAGE, total: 1 } } if @model

    { data: [ record ], meta: { page: 2, per_page: 25, total: 3912 } }
  end

  def record
    {
      id: 1042, created_at: "2026-10-18T14:32:08Z", updated_at: "2026-10-23T09:15:41Z",
      codigo: "PED-1042", cliente_id: 318, status: "enviado", total: "1240.00", entregar_ate: "2026-10-25",
      nota_fiscal: { filename: "nf-1042.pdf", content_type: "application/pdf", byte_size: 48213, url: "#{@origin}/…" }
    }
  end

  def new_record
    { codigo: "PED-1043", cliente_id: 318, status: "em_aberto", total: "89.90", entregar_ate: "2026-11-04" }
  end

  # The body Api::BaseController#render_api_error writes, with the message in the reader's locale:
  # 422 and 409 as render_model_failure builds them from the record's errors.
  # reason :restrict_dependent is the 409 of a DELETE: a base error, never a repeated code.
  # reason :query is the 422 of a list: a refused query parameter, as Api::RecordsController writes it.
  def error(status, reason = nil)
    code, message = {
      400 => [ "validation", "validation" ], 401 => [ "unauthorized", "unauthorized" ], 403 => [ "forbidden", "forbidden" ],
      404 => [ "not_found", "not_found" ], 409 => [ "conflict", nil ], 413 => [ "payload_too_large", "payload_too_large" ],
      415 => [ "unsupported_media_type", "unsupported_media_type" ], 422 => [ "validation", nil ], 429 => [ "rate_limited", "rate_limited" ]
    }.fetch(status)
    error = { status: status, code: code }
    if message
      error[:messages] = [ I18n.t("api.errors.#{message}") ]
    elsif reason == :query
      text = I18n.t("api.errors.query.inclusion", values: Formable::Catalog::DIRECTIONS.join(", "))
      error[:messages] = [ "dir #{text}" ]
      error[:fields] = { dir: [ text ] }
    elsif reason == :restrict_dependent
      text = I18n.t("activerecord.errors.models.record.attributes.base.restrict_dependent")
      error[:messages] = [ text ]
      error[:fields] = { base: [ text ] }
    else
      field, label, kind = if @model
        status == 409 ? conflict_field : validation_field
      else
        status == 409 ? [ :codigo, "Código", :taken ] : [ :cliente_id, "Cliente", :blank ]
      end
      if kind == :key_taken
        text = I18n.t("activerecord.errors.models.record.attributes.base.taken", attributes: label)
        error[:messages] = [ text ]
        error[:fields] = { base: [ text ] }
      elsif field
        text = I18n.t("errors.messages.#{kind}")
        error[:messages] = [ "#{label} #{text}" ]
        error[:fields] = { field => [ text ] }
      else
        error[:messages] = [ I18n.t("api.errors.validation") ]
      end
    end
    [ status, { error: error } ]
  end

  def request(section, language, scheme)
    url = "#{@origin}#{section.path}"
    body = JSON.pretty_generate(section.body) if section.body
    send(:"#{language}_request", section.http_method, url, scheme, body)
  end

  def curl_request(http_method, url, scheme, body)
    # -g: the brackets of filter[key][] are not a curl glob.
    parts = [ "curl#{" -g" if url.include?("[")}#{" -X #{http_method}" unless http_method == "GET"} \"#{url}\"" ]
    parts << '  -H "Authorization: Bearer $TOKEN"' if scheme == "bearer"
    parts << '  -u "$EMAIL:$PASSWORD"' if scheme == "basic"
    parts.push('  -H "Content-Type: application/json"', "  -d '#{body}'") if body
    parts.join(" \\\n")
  end

  # DELETE answers 204 without a body: the JS and Python examples do not read JSON from it.
  def js_request(http_method, url, scheme, body)
    headers = []
    headers << "    Authorization: `Bearer ${token}`," if scheme == "bearer"
    headers << "    Authorization: `Basic ${btoa(`${email}:${password}`)}`," if scheme == "basic"
    headers << '    "Content-Type": "application/json",' if body
    lines = [ "const res = await fetch(\"#{url}\", {", "  method: \"#{http_method}\"," ]
    lines.push("  headers: {", *headers, "  },") if headers.any?
    lines << "  body: JSON.stringify(#{body.gsub("\n", "\n  ")})," if body
    lines << "});"
    lines << "const { data } = await res.json();" unless http_method == "DELETE"
    lines.join("\n")
  end

  def python_request(http_method, url, scheme, body)
    arguments = [ "    \"#{url}\"," ]
    arguments << '    headers={"Authorization": f"Bearer {token}"},' if scheme == "bearer"
    arguments << "    auth=(email, password)," if scheme == "basic"
    arguments << "    json=#{body.gsub("\n", "\n    ")}," if body
    lines = [ "import requests", "", "res = requests.#{http_method.downcase}(", *arguments, ")" ]
    lines << 'data = res.json()["data"]' unless http_method == "DELETE"
    lines.join("\n")
  end
end
