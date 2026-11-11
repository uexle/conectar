require "test_helper"

class ApplicationLayoutTest < ActionView::TestCase
  test "marks the document and loads Geist by default" do
    html = render_layout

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
