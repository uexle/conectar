require "test_helper"

class Landing::PageTest < ViewComponent::TestCase
  test "the visitor preview shows the full composition and links for a public visitor" do
    render_preview(:visitor, from: LandingPreview)

    assert_selector "header h1", text: "Keep your data in order."
    assert_selector "header h1 [data-landing-hero-target=copy][hidden]", text: "From table to API, in one place.", visible: :all
    assert_text "Model your data, work with it in tables"
    assert_selector "header a[href='/signup']", text: "Create account"
    assert_selector "main a[href='/docs']", text: /View the API guide/
    assert_selector ".landing-journey-flow > li", count: 5
    assert_text "Order #1041 is available through a GET request."
    assert_selector "#documentation", text: "Publish the table and the API is ready."
    assert_selector "#documentation a[href='/docs'].text-ui-accent", text: /View the API guide/
    assert_selector "#landing-request pre", text: "/api/projects/loja/pedidos?page=1"
    assert_selector "#landing-response [role=tab]", count: 4
    assert_no_selector "#landing-response button[data-action='clipboard#copy']"
    assert_selector "#pricing dl:first-of-type dd", text: Organizations::Project::PLAN_LIMIT.to_s
    assert_selector "#pricing button[disabled]", text: "Not yet available"
    assert_selector "footer form[action='/preferences']", count: 2
  end

  test "the signed-in preview points account actions to the dashboard and plans" do
    render_preview(:signed_in, from: LandingPreview)

    assert_selector "main a[href='/dashboard']", text: "Dashboard"
    assert_selector "#pricing a[href='/dashboard/plan']", text: "Plans"
    assert_no_selector "main a[href='/signup']"
  end

  test "the Portuguese rendering includes the two approved headlines and the same order throughout" do
    render_preview(:visitor_in_portuguese, from: LandingPreview)

    assert_selector "[lang=pt-BR] main"

    assert_selector "h1", text: "Os seus dados, em ordem."
    assert_selector "h1 [data-landing-hero-target=copy][hidden]", text: "Da tabela à API, no mesmo lugar.", visible: :all
    assert_selector "td", text: "Padaria Bom Dia"
    assert_selector "[aria-labelledby=landing-record-title]", text: "/api/projects/loja/pedidos/1041"
    assert_selector "li[aria-current=true]", text: "Histórico"
    assert_text "Ana Lima editou 1 campo"
  end
end
