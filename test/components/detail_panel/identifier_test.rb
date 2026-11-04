require "test_helper"

class DetailPanel::IdentifierTest < ViewComponent::TestCase
  test "presents the immutable identifier with a copy control and explanation" do
    render_inline(DetailPanel::Identifier.new(label: "Identifier", value: "project123", hint: "Cannot be changed"))

    assert_text "Identifier"
    assert_selector "input[readonly][value='project123'][aria-label='Identifier']"
    assert_selector "button[aria-label='Copy Identifier']"
    assert_selector "[data-clipboard-text-value='project123']"
    assert_text "Cannot be changed"
  end
end
