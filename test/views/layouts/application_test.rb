require "test_helper"

class ApplicationLayoutTest < ActionView::TestCase
  test "keeps the current shell untouched with the flag off" do
    html = render_layout

    assert_select_in html, "html[data-ui]", count: 0
    assert_no_match(/family=Geist/, html)
  end

  test "marks the document and loads Geist with the flag on" do
    html = with_new_interface(true) { render_layout }

    assert_select_in html, "html[data-ui]"
    assert_match(/family=Geist:wght@400;500;600&family=Geist\+Mono/, html)
  end

  private
    def render_layout
      render template: "layouts/application", locals: {}
    end

    def assert_select_in(html, selector, **options)
      assert_select Nokogiri::HTML5(html), selector, **options
    end
end
