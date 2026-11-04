require "test_helper"

class DetailPanel::CaptionTest < ViewComponent::TestCase
  test "presents supporting text" do
    render_inline(DetailPanel::Caption.new(text: "Visible to your team"))

    assert_text "Visible to your team"
  end
end
