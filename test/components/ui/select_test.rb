require "test_helper"

class Ui::SelectTest < ViewComponent::TestCase
  include ComponentTestHelper

  OPTIONS = [ [ "Draft", "draft" ], [ "Published", "published" ] ].freeze
  Page = Struct.new(:status, keyword_init: true)

  test "renders one option per pair with the selected one marked" do
    render_inline(Ui::Select.new(name: "status", options: OPTIONS, selected: "published"))

    assert_selector "select[name=status][id=status] option", count: 2
    assert_selector "option[value=published][selected]", text: "Published"
    assert_no_selector "option[value=draft][selected]"
  end

  test "draws its own caret instead of the native arrow" do
    render_inline(Ui::Select.new(name: "status", options: OPTIONS))

    assert_selector "span.relative > select.appearance-none"
    assert_selector "span.relative > svg[aria-hidden=true]"
  end

  test "include_blank adds an empty option first, with the given text" do
    render_inline(Ui::Select.new(name: "status", options: OPTIONS, include_blank: "Choose"))

    assert_selector "option", count: 3
    assert_equal [ "Choose", "Draft", "Published" ], page.all("option").map(&:text)
    assert_selector "option[value='']", text: "Choose"
  end

  test "with a form the object value is selected" do
    form = ActionView::Helpers::FormBuilder.new(:page, Page.new(status: "draft"), ActionView::Base.empty, {})
    render_inline(Ui::Select.new(form:, attribute: :status, options: OPTIONS))

    assert_selector "select[name='page[status]'] option[value=draft][selected]"
  end

  test "bare drops the border and the surface and stays 40 px tall" do
    render_inline(Ui::Select.new(name: "which", options: OPTIONS, bare: true, aria: { label: "Which" }))

    assert_selector "select.h-10.bg-transparent[aria-label=Which]"
    assert_no_selector "select.border"
  end

  test "needs options, a name and refuses class" do
    assert_raises(ArgumentError) { Ui::Select.new(name: "s") }
    assert_raises(ArgumentError) { Ui::Select.new(options: OPTIONS) }
    assert_raises(ArgumentError) { Ui::Select.new(name: "s", options: OPTIONS, class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::SelectPreview
  end
end
