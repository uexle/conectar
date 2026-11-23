require "test_helper"

class Home::PublicationTest < ViewComponent::TestCase
  test "says what happened in the tone of a status and keeps its actions after the sentence" do
    render_inline(Home::Publication.new(title: "Suppliers was not published", text: "Failed 2 hours ago: CNPJ repeats", tone: :danger)) do
      "<a href=\"/models/1\">See in Structure</a>".html_safe
    end

    assert_selector "div p", text: "Suppliers was not published"
    assert_selector "div p", text: "Failed 2 hours ago: CNPJ repeats"
    assert_selector "span[aria-hidden=true] .bg-ui-danger"
    assert_selector "div.justify-end a[href='/models/1']", text: "See in Structure"
  end

  test "has no actions without content, and needs a title and a known tone" do
    render_inline(Home::Publication.new(title: "Suppliers is being published", text: nil, tone: :accent))
    assert_no_selector ".justify-end"
    assert_raises(ArgumentError) { Home::Publication.new(title: "", text: nil) }
    assert_raises(ArgumentError) { Home::Publication.new(title: "x", text: nil, tone: :info) }
  end
end
