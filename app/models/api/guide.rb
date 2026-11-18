# The API guide's content (docs/product/behavior.md § API gerada): the Começo and Registros sections,
# the request examples in curl / JS / Python with Bearer or Basic, the responses by status code and
# the fields of each records call. One source: the public guide (/docs) shows it over a fictional
# project, the tenant reference (#516) builds it with its own origin, project and table. The prose
# lives in config/locales (docs.sections.*, docs.notes.*, docs.fields.*).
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

  def initialize(origin:, project: "loja", table: "pedidos")
    @origin = origin
    @base = "/api/projects/#{project}/#{table}"
  end

  def sections = SECTIONS.map { |id| section(id) }

  def section(id)
    case id
    when "token"
      build(id, "POST", "/api/tokens", body: { email: "ana@example.com", password: "••••••••" },
            responses: [ [ 200, { data: { token: "eyJhbGciOiJIUzI1NiJ9…", token_type: "Bearer", expires_in: 3600 } } ], error(401), error(429) ])
    when "authentication"
      build(id, "GET", @base, responses: [ [ 200, list ], error(400), error(401), error(403) ])
    when "envelope"
      build(id, responses: [ [ 200, list, :list ], [ 200, { data: { id: 1042, codigo: "PED-1042" } }, :item ] ])
    when "pagination"
      build(id, "GET", "#{@base}?page=2&per_page=25", responses: [ [ 200, list ], error(401) ])
    when "errors"
      build(id, responses: [ 422, 401, 403, 404, 409, 413, 415, 429 ].map { |status| error(status) })
    when "rate-limit"
      build(id, responses: [ error(429) ])
    when "records-list"
      build(id, "GET", "#{@base}?page=2", responses: [ [ 200, list ], error(401), error(403), error(429) ],
            fields: fields(%w[page per_page], SYSTEM_FIELDS, WRITE_FIELDS, %w[nota_fiscal]))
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
    schemes = section.authenticated? ? SCHEMES.keys : [ nil ]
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
  def error(status, reason = nil)
    code, message = {
      400 => [ "validation", "validation" ], 401 => [ "unauthorized", "unauthorized" ], 403 => [ "forbidden", "forbidden" ],
      404 => [ "not_found", "not_found" ], 409 => [ "conflict", nil ], 413 => [ "payload_too_large", "payload_too_large" ],
      415 => [ "unsupported_media_type", "unsupported_media_type" ], 422 => [ "validation", nil ], 429 => [ "rate_limited", "rate_limited" ]
    }.fetch(status)
    error = { status: status, code: code }
    if message
      error[:messages] = [ I18n.t("api.errors.#{message}") ]
    elsif reason == :restrict_dependent
      text = I18n.t("activerecord.errors.models.record.attributes.base.restrict_dependent")
      error[:messages] = [ text ]
      error[:fields] = { base: [ text ] }
    else
      field, label, kind = status == 409 ? [ :codigo, "Código", :taken ] : [ :cliente_id, "Cliente", :blank ]
      text = I18n.t("errors.messages.#{kind}")
      error[:messages] = [ "#{label} #{text}" ]
      error[:fields] = { field => [ text ] }
    end
    [ status, { error: error } ]
  end

  def request(section, language, scheme)
    url = "#{@origin}#{section.path}"
    body = JSON.pretty_generate(section.body) if section.body
    send(:"#{language}_request", section.http_method, url, scheme, body)
  end

  def curl_request(http_method, url, scheme, body)
    parts = [ "curl#{" -X #{http_method}" unless http_method == "GET"} \"#{url}\"" ]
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
