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
    assert_equal [ 422, 401, 403, 413, 415, 429 ], @guide.section("errors").responses.map(&:code)
    {
      400 => "validation", 401 => "unauthorized", 403 => "forbidden", 413 => "payload_too_large",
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

  test "refuses an unknown section" do
    assert_raises(ArgumentError) { @guide.section("list") }
  end
end
