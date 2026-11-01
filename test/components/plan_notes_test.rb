require "test_helper"

class PlanNotesTest < ViewComponent::TestCase
  test "says what happens at the ceiling, with an icon before the text" do
    render_inline(PlanNotes.new)

    assert_selector "#plan-notes h2", text: "Good to know"
    assert_selector "li#plan-ceiling svg[aria-hidden=true]", text: ""
    assert_selector "li#plan-ceiling", text: /nothing is lost/
    assert_no_selector "#plan-usage"
  end

  test "with the settings address it also says where the usage shows" do
    render_inline(PlanNotes.new(usage_href: "https://acme.conectar.app/settings"))

    assert_selector "li#plan-usage svg[aria-hidden=true]"
    assert_selector "li#plan-usage a[href='https://acme.conectar.app/settings']", text: "See usage in Settings"
  end

  test "speaks pt-BR and refuses outside classes" do
    I18n.with_locale(:"pt-BR") { render_inline(PlanNotes.new) }

    assert_selector "#plan-notes h2", text: "Bom saber"
    assert_raises(ArgumentError) { PlanNotes.new(class: "mt-2") }
  end
end
