require "test_helper"

class Tenant::MissingEnvironmentsControllerTest < ActionDispatch::IntegrationTest
  test "shows the same branded 404 for an unknown or unready environment" do
    host! "unavailable.conectar.localhost"
    headers = { "Accept-Language" => "pt-BR" }

    get "/projects", headers: headers
    assert_response :not_found
    assert_select "h1", text: "Este endereço não tem um ambiente"
    assert_select "main img[alt=conectar]"
    assert_select "main code", text: "unavailable.conectar.localhost"
    assert_select "main a[href=?]", root_url(host: Tenancy::Host.apex), text: "Ir para o conectar"
    missing_body = response.body

    Platform::Organization.create!(name: "Private Name", slug: "unavailable", created_by: platform_users(:one), plan: "test", status: "processing")

    get "/projects", headers: headers
    assert_response :not_found
    assert_equal missing_body, response.body
  end

  test "uses generic copy for a tenant address outside the slug format" do
    host! "not-a-slug.conectar.localhost"

    get "/"

    assert_response :not_found
    assert_select "h1", text: "This address has no environment"
    assert_select "main code", count: 0
    assert_not_includes response.body, "not-a-slug.conectar.localhost"
  end

  test "leaves API, non-HTML, health, and asset responses alone" do
    host! "unavailable.conectar.localhost"

    [ "/api/account", "/api", "/cable", "/projects.json", "/assets/missing.css", "/brand/missing.svg" ].each do |path|
      get path
      assert_response :not_found
      assert_select "h1", text: "This address has no environment", count: 0
    end

    [ "/up.html", "/cable//", "/cable.html", "/cable/extra" ].each do |path|
      get path
      assert_response :not_found
      assert_equal "text/html", response.media_type
      assert_select "h1", text: "This address has no environment", count: 0
    end

    get "/projects", headers: { "Accept" => "application/json" }
    assert_response :not_found
    assert_select "h1", text: "This address has no environment", count: 0

    get "/up"
    assert_response :not_found
    assert_select "h1", text: "This address has no environment", count: 0

    head "/projects"
    assert_response :not_found
    assert_empty response.body

    host! Tenancy::Host.apex
    get "/up"
    assert_response :success
  end
end
