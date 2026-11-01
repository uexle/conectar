require "test_helper"

class Portal::PlansControllerTest < ActionDispatch::IntegrationTest
  test "requires authentication" do
    get plan_url

    assert_redirected_to login_url
  end

  test "without an environment the comparison offers to create one" do
    sign_in_as platform_users(:one)
    get plan_url

    assert_response :success
    assert_select "title", text: "Plan · conectar"
    assert_select "main h1", text: "Plan"
    assert_select "main h1 + p", text: "You don't have an environment yet. Every environment starts on the Test plan, free."
    assert_select "#plan-comparison table", count: 1
    assert_select "#plan-comparison th[scope=col]", text: /Test\s+Free/
    assert_select "#plan-comparison th[scope=col]", text: /Standard\s+Free/
    assert_select "#plan-comparison", text: /Coming soon/, count: 0
    assert_select "#plan-comparison th[aria-current]", false
    assert_select "#plan-comparison", text: /Your plan/, count: 0
    assert_select "a#plan-create[href=?]", dashboard_path(step: "environment"), text: "Create environment"
    assert_select "button#plan-request[disabled]", text: "Request Standard"
    assert_select "#plan-request-hint", false
    assert_select "#plan-notes h2", text: "Good to know"
    assert_select "#plan-notes li", count: 1
    assert_select "#plan-ceiling", text: /nothing is lost/
    assert_select "#plan-usage", false
    assert_select "aside a[data-nav-key=plan][href=?][aria-current=page]", plan_path
    assert_select "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Plan"
    assert_select "a[href*=admin]", false
  end

  test "the ceilings follow the tenant models and the standard plan has none" do
    sign_in_as platform_users(:one)
    get plan_url, headers: { "Accept-Language" => "pt-BR" }

    rows = css_select("#plan-comparison tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
    assert_includes rows, [ "Projetos", Organizations::Project::PLAN_LIMIT.to_s, "Sem limite" ]
    assert_includes rows, [ "Tabelas publicadas", Organizations::Model::PLAN_LIMIT.to_s, "Sem limite" ]
    assert_includes rows, [ "Pessoas", Organizations::User::PLAN_LIMIT.to_s, "Sem limite" ]
    assert_includes rows, [ "API gerada para cada tabela", "Incluído", "Incluído" ]
    assert_select "#plan-comparison tbody th[scope=row]", text: "Quanto cabe no ambiente"
    assert_select "#plan-comparison tbody th[scope=row]", text: "Nos dois planos"
  end

  test "on the test plan the column is marked and usage links into the ready environment" do
    organization = create_organization(status: "success")
    sign_in_as platform_users(:one)
    get plan_url, headers: { "Accept-Language" => "pt-BR" }

    assert_select "main h1 + p", text: "Acme está no plano Teste. Os dois planos são grátis nesta fase."
    assert_select "#plan-comparison th[data-plan=test][aria-current=true]", text: /Seu plano/
    assert_select "#plan-create", false
    assert_select "#plan-request[disabled]", text: "Solicitar o Padrão"
    assert_select "#plan-usage", text: /Quanto você já usou aparece dentro do ambiente\./
    assert_select "#plan-usage a[href=?]", "http://acme.conectar.localhost/settings", text: "Ver uso em Configurações"

    organization.update_columns(status: "processing")
    get plan_url
    assert_select "#plan-comparison th[data-plan=test][aria-current=true]"
    assert_select "#plan-usage", false
  end

  test "on the standard plan its column is marked and there is nothing to request" do
    create_organization(status: "success").update_column(:plan, "standard")
    sign_in_as platform_users(:one)
    get plan_url

    assert_select "aside button[aria-haspopup=menu]", text: /Standard/
    assert_select "#plan-comparison th[data-plan=standard][aria-current=true]", text: /Your plan/
    assert_select "#plan-comparison th[data-plan=test][aria-current]", false
    assert_select "#plan-request", false
  end

  test "does not write the plan" do
    organization = create_organization(status: "success")
    sign_in_as platform_users(:one)
    post "/dashboard/plan", params: { plan: "standard" }

    assert_response :not_found
    assert_equal "test", organization.reload.plan
  end

  test "does not serve the plan on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard/plan"

    assert_response :not_found
  end

  private
  def create_organization(status:)
    Platform::Organization.create!(name: "Acme", slug: "acme", created_by: platform_users(:one), plan: "test", status:)
  end
end
