require "test_helper"

class Landing::OrderGridTest < ViewComponent::TestCase
  test "shows the fictional order and no links that could navigate to a tenant" do
    render_inline(Landing::OrderGrid.new)

    assert_selector "table tbody tr", count: 3
    assert_selector "tr", text: /#1041.*Padaria Bom Dia.*Paid/m
    assert_no_selector "a, button, form"
  end
end
