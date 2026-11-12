require "test_helper"

class EnvironmentCardTest < ViewComponent::TestCase
  ORIGIN = "https://acme.conectar.app"

  test "welcome: identity, the address to copy, Open and the two next steps" do
    render_inline(EnvironmentCard.new(organization: organization, origin: ORIGIN))

    assert_selector "#environment-card[data-variant=welcome] h2", text: "Acme"
    assert_selector "input[readonly][value='#{ORIGIN}'][aria-label=Address]"
    assert_selector "form[action='/handoff/start/acme'][method=post][target=_blank] button#provisioning-open", text: "Open environment"
    assert_text "If you visit this address directly"
    assert_selector "h3", text: "After opening"
    assert_selector "li", count: 2
    assert_no_text(/wave|onda/i)
  end

  test "compact: the shortcut with the host and the links to the sheet and the plan" do
    render_inline(EnvironmentCard.new(organization: organization, origin: ORIGIN, variant: :compact))

    assert_selector "#environment-card[data-variant=compact] h2", text: "Acme"
    assert_text "acme.conectar.app"
    assert_selector "form[action='/handoff/start/acme'][method=post][target=_blank] button#environment-open"
    assert_selector "a[href='/dashboard/organization']", text: "See environment details"
    assert_selector "a[href='/dashboard/plan']", text: "Test plan"
    assert_no_selector "input, li, h3"
  end

  test "speaks pt-BR" do
    I18n.with_locale(:"pt-BR") { render_inline(EnvironmentCard.new(organization: organization, origin: ORIGIN, variant: :compact)) }

    assert_button "Abrir ambiente"
    assert_selector "a", text: "Plano Teste"
  end

  test "needs a ready organization, a known variant and refuses outside classes" do
    assert_raises(ArgumentError) { EnvironmentCard.new(organization: nil, origin: ORIGIN) }
    assert_raises(ArgumentError) { EnvironmentCard.new(organization: organization, origin: ORIGIN, variant: :big) }
    assert_raises(ArgumentError) { EnvironmentCard.new(organization: organization, origin: ORIGIN, class: "mt-2") }
  end

  test "every preview scenario renders" do
    EnvironmentCardPreview.public_instance_methods(false).each do |scenario|
      render_preview(scenario)
      assert_selector "#environment-card", count: 1
    end
  end

  private
  def organization = Platform::Organization.new(name: "Acme", slug: "acme", plan: "test", status: "success")
end
