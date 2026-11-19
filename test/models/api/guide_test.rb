require "test_helper"

# The guide's examples are contract: each one matches docs/product/behavior.md § API gerada.
class Api::GuideTest < ActiveSupport::TestCase
  setup { @guide = Api::Guide.new(origin: "https://exemplo.conectar.localhost") }

  test "the route lists the same sections" do
    regexp = Rails.application.routes.routes.find { |route| route.name == "docs" }.requirements[:section]

    assert_equal Api::Guide::SECTIONS, Api::Guide::SECTIONS.select { |id| regexp.match?(id) }
    assert_no_match regexp, "list"
  end

  test "getting a token posts email and password without a data envelope and answers in data" do
    token = @guide.section("token")
    curl = @guide.request_variants(token).find { |variant| variant[:match] == { "lang" => "curl" } }[:code]

    assert_equal 3, @guide.request_variants(token).size
    assert_match %r{\Acurl -X POST "https://exemplo.conectar.localhost/api/tokens"}, curl
    assert_includes curl, '"email": "ana@example.com"'
    assert_not_includes curl, '"data"'
    assert_not_includes curl, "Authorization"
    assert_equal({ "token" => "eyJhbGciOiJIUzI1NiJ9…", "token_type" => "Bearer", "expires_in" => 3600 }, JSON.parse(token.responses.first.body)["data"])
    assert_equal [ 200, 401, 429 ], token.responses.map(&:code)
  end

  test "authenticated examples come in six combinations, Bearer or Basic" do
    variants = @guide.request_variants(@guide.section("authentication"))

    assert_equal 6, variants.size
    assert_equal Api::Guide::SCHEMES.keys.product(Api::Guide::LANGUAGES.keys), variants.map { |variant| variant[:match].values_at("auth", "lang") }
    variants.each do |variant|
      bearer = variant[:code].include?("Bearer")
      basic = variant[:code].match?(/Basic|-u "|auth=/)
      assert_equal variant[:match]["auth"] == "bearer", bearer, variant[:code]
      assert_equal variant[:match]["auth"] == "basic", basic, variant[:code]
      assert_includes variant[:code], "https://exemplo.conectar.localhost/api/projects/loja/pedidos"
    end
  end

  test "responses follow the envelope, pagination and error contract" do
    list = JSON.parse(@guide.section("pagination").responses.first.body)
    assert_equal %w[data meta], list.keys
    assert_equal({ "page" => 2, "per_page" => 25, "total" => 3912 }, list["meta"])
    assert_equal %w[id created_at updated_at codigo cliente_id status total entregar_ate nota_fiscal], list["data"].first.keys

    assert_equal [ 200, 400, 401, 403 ], @guide.section("authentication").responses.map(&:code)
    assert_equal [ 422, 401, 403, 404, 409, 413, 415, 429 ], @guide.section("errors").responses.map(&:code)
    {
      400 => "validation", 401 => "unauthorized", 403 => "forbidden", 404 => "not_found", 409 => "conflict", 413 => "payload_too_large",
      415 => "unsupported_media_type", 422 => "validation", 429 => "rate_limited"
    }.each do |status, code|
      response = (@guide.section("errors").responses + @guide.section("authentication").responses).find { |each| each.code == status }
      error = JSON.parse(response.body)["error"]
      assert_equal [ status, code ], error.values_at("status", "code")
      assert_kind_of Array, error["messages"]
    end
    assert_equal({ "cliente_id" => [ "can't be blank" ] }, JSON.parse(@guide.section("errors").responses.first.body)["error"]["fields"])
  end

  test "status tones: 2xx success, 4xx warning" do
    assert_equal %i[success warning warning warning], @guide.section("authentication").responses.map(&:tone)
    assert_equal %w[list item], @guide.section("envelope").responses.map(&:label)
  end

  test "records sections: method, path and body of each call" do
    base = "https://exemplo.conectar.localhost/api/projects/loja/pedidos"
    {
      "records-list" => [ "GET", "#{base}?q=PED&filter[status][]=enviado&sort=entregar_ate&dir=desc&page=2" ], "records-show" => [ "GET", "#{base}/1042" ], "records-create" => [ "POST", base ],
      "records-update" => [ "PATCH", "#{base}/1042" ], "records-delete" => [ "DELETE", "#{base}/1042" ]
    }.each do |id, (http_method, url)|
      section = @guide.section(id)
      variants = @guide.request_variants(section)

      assert_equal [ http_method, true, true ], [ section.http_method, section.route?, section.authenticated? ], id
      assert_equal "records", section.group
      assert_equal 6, variants.size, id
      variants.each { |variant| assert_includes variant[:code], "\"#{url}\"", id }
      assert_match(/\Acurl#{" -g" if url.include?("[")}#{" -X #{http_method}" unless http_method == "GET"} "/, variants.first[:code], id)
    end

    assert_equal({ data: { codigo: "PED-1043", cliente_id: 318, status: "em_aberto", total: "89.90", entregar_ate: "2026-11-04" } }, @guide.section("records-create").body)
    assert_equal({ data: { status: "pago" } }, @guide.section("records-update").body)
    assert_nil @guide.section("records-delete").body
    assert_nil @guide.section("records-list").body
  end

  test "deleting answers 204 without a body, so JS and Python do not read JSON" do
    section = @guide.section("records-delete")
    codes = @guide.request_variants(section).to_h { |variant| [ variant[:match].values_at("auth", "lang"), variant[:code] ] }

    assert_not_includes codes[%w[bearer js]], "json()"
    assert_not_includes codes[%w[basic python]], "json()"
    assert_not_includes codes[%w[bearer curl]], "-d '"
    assert_includes @guide.request_variants(@guide.section("records-show")).find { |v| v[:match]["lang"] == "js" }[:code], "await res.json()"
    assert_equal "", section.responses.first.body
    assert_equal "", @guide.response_variants(section).first[:code]
  end

  test "records responses in order, with 201 on create and 204 on delete" do
    {
      "records-list" => [ 200, 422, 401, 403, 429 ], "records-show" => [ 200, 404, 401, 403 ], "records-create" => [ 201, 422, 409, 403 ],
      "records-update" => [ 200, 422, 404, 409 ], "records-delete" => [ 204, 404, 403, 409 ]
    }.each do |id, codes|
      responses = @guide.section(id).responses

      assert_equal codes, responses.map(&:code), id
      assert_equal [ :success ] + [ :warning ] * (codes.size - 1), responses.map(&:tone), id
      assert(responses.all? { |response| response.note.present? }, id)
    end

    assert_equal %w[data meta], JSON.parse(@guide.section("records-list").responses.first.body).keys
    assert_equal 1042, JSON.parse(@guide.section("records-show").responses.first.body)["data"]["id"]
    created = JSON.parse(@guide.section("records-create").responses.first.body)["data"]
    assert_equal %w[id created_at updated_at codigo cliente_id status total entregar_ate], created.keys
    assert_equal "PED-1043", created["codigo"]
    updated = JSON.parse(@guide.section("records-update").responses.first.body)["data"]
    assert_equal [ "pago", "2026-10-30T10:05:47Z" ], updated.values_at("status", "updated_at")
  end

  test "404 and 409 carry the code and messages of Api::BaseController" do
    I18n.with_locale(:"pt-BR") do
      guide = Api::Guide.new(origin: "https://exemplo.conectar.localhost")
      not_found = JSON.parse(guide.section("records-show").responses.second.body)["error"]
      conflict = JSON.parse(guide.section("records-create").responses.third.body)["error"]

      assert_equal({ "status" => 404, "code" => "not_found", "messages" => [ I18n.t("api.errors.not_found") ] }, not_found)
      assert_equal [ 409, "conflict" ], conflict.values_at("status", "code")
      assert_equal [ "Código #{I18n.t("errors.messages.taken")}" ], conflict["messages"]
      assert_equal({ "codigo" => [ I18n.t("errors.messages.taken") ] }, conflict["fields"])
    end
  end

  test "create and update examples wrap the body in data, in curl, JS and Python" do
    %w[records-create records-update].each do |id|
      section = @guide.section(id)

      assert_equal [ "data" ], section.body.keys.map(&:to_s), id
      @guide.request_variants(section).each { |variant| assert_includes variant[:code], '"data": {', "#{id} #{variant[:match]}" }
    end
  end

  test "the 409 of delete is the dependency restriction in base, not a repeated code" do
    I18n.with_locale(:"pt-BR") do
      conflict = JSON.parse(Api::Guide.new(origin: "https://exemplo.conectar.localhost").section("records-delete").responses.last.body)["error"]
      text = I18n.t("activerecord.errors.models.record.attributes.base.restrict_dependent")

      assert_equal [ 409, "conflict" ], conflict.values_at("status", "code")
      assert_equal [ text ], conflict["messages"]
      assert_equal({ "base" => [ text ] }, conflict["fields"])
      assert_not_includes conflict.to_json, I18n.t("errors.messages.taken")
    end
  end

  test "fields by section: the record for list and show, what is written for create and update, none to delete" do
    keys = ->(id) { @guide.section(id).fields.map(&:key) }
    record = %w[id created_at updated_at codigo cliente_id status total entregar_ate nota_fiscal]
    written = %w[codigo cliente_id status total entregar_ate nota_fiscal]

    assert_equal %w[page per_page q filter[status][] sort dir] + record, keys.("records-list")
    assert_equal record, keys.("records-show")
    assert_equal written, keys.("records-create")
    assert_equal written, keys.("records-update")
    assert_empty keys.("records-delete")
    (Api::Guide::GROUPS["start"]).each { |id| assert_empty keys.(id), id }
    assert_match(/base64/, @guide.section("records-create").fields.last.rule)
    assert_match(/10 min/, @guide.section("records-show").fields.last.rule)
    assert(@guide.section("records-list").fields.all? { |field| field.type.present? && field.rule.present? })
  end

  test "the list asks with search, filter and sort, and its 422 names the refused parameter" do
    I18n.with_locale(:"pt-BR") do
      guide = Api::Guide.new(origin: "https://exemplo.conectar.localhost")
      section = guide.section("records-list")
      fields = section.fields.index_by(&:key)
      error = JSON.parse(section.responses.second.body)["error"]
      codes = guide.request_variants(section).to_h { |variant| [ variant[:match].values_at("auth", "lang"), variant[:code] ] }
      url = "https://exemplo.conectar.localhost/api/projects/loja/pedidos?q=PED&filter[status][]=enviado&sort=entregar_ate&dir=desc&page=2"

      assert_equal 6, codes.size
      assert codes.values.all? { |code| code.include?(url) }
      assert_match(/\Acurl -g "/, codes[%w[bearer curl]])
      assert_equal [ 422, "validation", [ "dir aceita só: asc, desc" ], { "dir" => [ "aceita só: asc, desc" ] } ], error.values_at("status", "code", "messages", "fields")
      assert_equal I18n.t("docs.sections.records_list.notes.422"), section.responses.second.note
      assert_equal "Status · em_aberto, pago, enviado, entregue, cancelado. Repetido, qualquer um dos valores; outro filtro soma com E.", fields["filter[status][]"].rule
      assert_equal "Ordena por id, codigo, cliente_id, status, total, entregar_ate. Padrão id; empate pelo id.", fields["sort"].rule
      assert_equal %w[ parâmetro ] * 3, fields.values_at("q", "sort", "dir").map(&:type)
      assert_equal "parâmetro, repetível", fields["filter[status][]"].type
    end
  end

  test "over a model: the query fields follow its catalog, booleans filter too and no filter without one" do
    I18n.with_locale(:"pt-BR") do
      guide = model_guide(extra: [ { "identifier" => "done", "name" => "Feita", "kind" => "boolean", "required" => false, "unique" => false,
                                     "read" => { "key" => "done", "format" => "boolean" }, "write" => { "keys" => [ "done" ], "formats" => [ "boolean" ] } } ])
      fields = guide.section("records-list").fields.index_by(&:key)

      assert_equal %w[ page per_page q filter[status][] filter[done][] sort dir ], fields.keys.first(7)
      assert_equal "Situação · aberta, fechada. Repetido, qualquer um dos valores; outro filtro soma com E.", fields["filter[status][]"].rule
      assert_equal "Feita · true, false. Repetido, qualquer um dos valores; outro filtro soma com E.", fields["filter[done][]"].rule
      assert_equal "Ordena por id, title, status, done, customer_id. Padrão id; empate pelo id.", fields["sort"].rule
      assert_equal 422, guide.section("records-list").responses.second.code

      plain = model_guide(filters: false)
      list = plain.section("records-list")
      assert_equal %w[ page per_page q sort dir ], list.fields.map(&:key).first(5)
      assert_not(list.fields.any? { |field| field.key.start_with?("filter") })
      assert_includes plain.request_variants(list).first[:code], "\"https://acme.conectar.localhost/api/projects/abcdefghijkl/notes?page=1\""
      assert_match(/\Acurl "/, plain.request_variants(list).first[:code])
    end
  end

  test "nothing internal in the examples" do
    text = Api::Guide::SECTIONS.flat_map do |id|
      section = @guide.section(id)
      (section.request? ? @guide.request_variants(section).map { |variant| variant[:code] } : []) + section.responses.flat_map { |response| [ response.body, response.note ] }
    end.join("\n")

    assert_not_includes text, "sqlite3"
  end

  test "refuses an unknown section" do
    assert_raises(ArgumentError) { @guide.section("list") }
  end

  # Over a model of Api::Description (#516): the shape Api::DescriptionTest asserts, held here as data.
  test "over a model: real origin, identifiers and table name, nothing of the fictional project" do
    guide = model_guide
    text = guide.sections.flat_map do |section|
      (section.request? ? guide.request_variants(section).map { |variant| variant[:code] } : []) + section.responses.map(&:body)
    end.join("\n")

    assert_equal "Notas", guide.table_name
    assert_includes text, "\"https://acme.conectar.localhost/api/projects/abcdefghijkl/notes?filter[status][]=aberta&page=1\""
    assert_includes text, "\"https://acme.conectar.localhost/api/projects/abcdefghijkl/notes/1\""
    %w[exemplo. loja pedidos {id} PED-1042 codigo cliente_id].each { |fictional| assert_not_includes text, fictional }
    assert_equal "Listar Notas", I18n.with_locale(:"pt-BR") { I18n.t("docs.sections.records_list.title", table: guide.table_name) }
  end

  test "over a model: only the operations the person may call, in the records group" do
    guide = model_guide(operations: %w[ show update ])

    assert_equal Api::Guide::GROUPS["start"] + %w[ records-show records-update ], guide.sections.map(&:id)
    assert guide.available?("records-show")
    assert_not guide.available?("records-list")
    assert_not guide.available?("records-delete")
    assert_not guide.available?("nope")
    assert_raises(ArgumentError) { guide.section("records-delete") }
  end

  test "over a model: bodies and success responses are the description's, 204 without a body" do
    guide = model_guide
    operations = described["operations"].index_by { |operation| operation["name"] }

    assert_equal operations["create"]["request"], guide.section("records-create").body
    assert_equal operations["update"]["request"], guide.section("records-update").body
    assert_equal operations["list"]["response"], JSON.parse(guide.section("records-list").responses.first.body)
    assert_equal operations["show"]["response"], JSON.parse(guide.section("records-show").responses.first.body)
    assert_equal [ 201, operations["create"]["response"] ], [ guide.section("records-create").responses.first.code, JSON.parse(guide.section("records-create").responses.first.body) ]
    assert_equal [ 204, "" ], guide.section("records-delete").responses.first.then { |response| [ response.code, response.body ] }
    assert_equal operations["show"]["response"]["data"], JSON.parse(guide.section("envelope").responses.second.body)["data"]
  end

  test "over a model: codes by operation, 409 only with a unique field or key" do
    codes = ->(guide) { %w[ list show create update delete ].to_h { |name| [ name, guide.section("records-#{name}").responses.map(&:code) ] } }
    expected = { "list" => [ 200, 422, 401, 403, 429 ], "show" => [ 200, 404, 401, 403 ], "create" => [ 201, 422, 409, 403 ], "update" => [ 200, 422, 404, 409 ], "delete" => [ 204, 404, 403, 409 ] }

    assert_equal expected, codes.(model_guide)
    assert_equal expected.merge("create" => [ 201, 422, 403 ], "update" => [ 200, 422, 404 ]), codes.(model_guide(unique: false))
    assert_equal expected, codes.(model_guide(unique: false, unique_keys: [ { "attributes" => %w[ title status ] } ]))
  end

  test "over a model: 422 and 409 name a real field, never Código or Cliente" do
    I18n.with_locale(:"pt-BR") do
      invalid = JSON.parse(model_guide.section("records-create").responses.second.body)["error"]
      conflict = JSON.parse(model_guide.section("records-update").responses.last.body)["error"]
      keyed = JSON.parse(model_guide(unique: false, unique_keys: [ { "attributes" => %w[ title status ] } ]).section("records-create").responses.third.body)["error"]
      bare = JSON.parse(model_guide(required: false).section("records-create").responses.second.body)["error"]

      assert_equal [ [ "Cliente #{I18n.t("errors.messages.blank")}" ], { "customer_id" => [ I18n.t("errors.messages.blank") ] } ], invalid.values_at("messages", "fields")
      assert_equal [ [ "Título #{I18n.t("errors.messages.taken")}" ], { "title" => [ I18n.t("errors.messages.taken") ] } ], conflict.values_at("messages", "fields")
      text = I18n.t("activerecord.errors.models.record.attributes.base.taken", attributes: "Título e Situação")
      assert_equal [ [ text ], { "base" => [ text ] } ], keyed.values_at("messages", "fields")
      assert_equal [ 422, "validation", [ I18n.t("api.errors.validation") ] ], bare.values_at("status", "code", "messages")
      assert_not_includes [ invalid, conflict, keyed ].to_json, "Código"
    end
  end

  test "over a model: read keys for list and show, write keys for create and update, with type and rule" do
    I18n.with_locale(:"pt-BR") do
      guide = model_guide(owned: true)
      read = %w[ id created_at updated_at owned_by_id title status customer_id photo tags_ids ]
      fields = guide.section("records-create").fields.index_by(&:key)

      assert_equal %w[ page per_page q filter[status][] sort dir ] + read, guide.section("records-list").fields.map(&:key)
      assert_equal read, guide.section("records-show").fields.map(&:key)
      assert_equal %w[ title status customer customer_id photo tags_ids ], fields.keys
      assert_equal %w[ title status customer customer_id photo tags_ids ], guide.section("records-update").fields.map(&:key)
      assert_equal [ "texto", "Título · único." ], [ fields["title"].type, fields["title"].rule ]
      assert_equal "Situação · aberta, fechada.", fields["status"].rule
      assert_equal [ "id", "Cliente · obrigatório · aponta para customers." ], [ fields["customer_id"].type, fields["customer_id"].rule ]
      assert_match(/base64/, fields["photo"].rule)
      assert_match(/10 min/, guide.section("records-show").fields.find { |field| field.key == "photo" }.rule)
      assert_equal "lista de ids", fields["tags_ids"].type
      assert_not_includes model_guide.section("records-show").fields.map(&:key), "owned_by_id"
    end
  end

  test "over a model: only the schemes the environment allows" do
    guide = model_guide(schemes: %w[ basic ])
    variants = guide.request_variants(guide.section("records-list"))

    assert_equal [ "basic" ], variants.map { |variant| variant[:match]["auth"] }.uniq
    assert_equal 3, variants.size
    assert_equal 3, guide.request_variants(guide.section("token")).size
  end

  private

  def model_guide(schemes: Api::Guide::SCHEMES.keys, **options)
    Api::Guide.new(origin: "https://acme.conectar.localhost", project: "abcdefghijkl", model: described(**options), schemes:)
  end

  def described(operations: %w[ list show create update delete ], unique: true, required: true, owned: false, unique_keys: [], filters: true, extra: [])
    file = { "filename" => "example.pdf", "content_type" => "application/pdf", "byte_size" => 1024, "url" => "https://acme.conectar.localhost/rails/active_storage/blobs/x/example.pdf" }
    item = { "id" => 1, "created_at" => "2026-01-15T12:00:00Z", "updated_at" => "2026-01-15T12:00:00Z", "title" => "Example", "status" => "aberta",
             "customer_id" => 1, "photo" => file, "tags_ids" => [ 1 ] }
    request = { "data" => { "title" => "Example", "status" => "aberta", "customer_id" => 1,
                            "photo" => { "filename" => "example.pdf", "content_type" => "application/pdf", "data" => "JVBERi0xLjQ=" }, "tags_ids" => [ 1 ] } }
    base = "/api/projects/abcdefghijkl/notes"
    {
      "identifier" => "notes", "name" => "Notas", "owned" => owned, "junction" => false,
      "attributes" => [
        { "identifier" => "title", "name" => "Título", "kind" => "text", "required" => false, "unique" => unique,
          "read" => { "key" => "title", "format" => "text" }, "write" => { "keys" => [ "title" ], "formats" => [ "text" ] } },
        { "identifier" => "status", "name" => "Situação", "kind" => "enumeration", "required" => false, "unique" => false, "enum_values" => %w[ aberta fechada ],
          "read" => { "key" => "status", "format" => "enum" }, "write" => { "keys" => [ "status" ], "formats" => [ "enum" ] } },
        { "identifier" => "customer", "name" => "Cliente", "kind" => "relation", "required" => required, "unique" => false, "cardinality" => "n_to_one",
          "related_identifier" => "customers", "read" => { "key" => "customer_id", "format" => "id" }, "write" => { "keys" => %w[ customer customer_id ], "formats" => [ "id" ] } },
        { "identifier" => "photo", "name" => "Foto", "kind" => "file", "required" => false, "unique" => false,
          "read" => { "key" => "photo", "format" => "file", "url_expires_in" => 600 }, "write" => { "keys" => [ "photo" ], "formats" => [ "file_upload" ] } },
        { "identifier" => "tags", "name" => "Etiquetas", "kind" => "relation", "required" => false, "unique" => false, "cardinality" => "n_to_n",
          "related_identifier" => "tags", "read" => { "key" => "tags_ids", "format" => "id_array" }, "write" => { "keys" => [ "tags_ids" ], "formats" => [ "id_array" ] } }
      ].select { |attribute| filters || attribute["kind"] != "enumeration" } + extra,
      "unique_keys" => unique_keys,
      "operations" => Api::Description::OPERATIONS.select { |operation| operations.include?(operation["name"]) }.map do |operation|
        response = { "list" => { "data" => [ item ], "meta" => { "page" => 1, "per_page" => 25, "total" => 1 } }, "delete" => nil }.fetch(operation["name"], { "data" => item })
        { **operation.slice("name", "method", "action", "status"), "path" => operation["item"] ? "#{base}/{id}" : base,
          "request" => (request if operation["name"].in?(%w[ create update ])), "response" => response }
      end
    }
  end
end
