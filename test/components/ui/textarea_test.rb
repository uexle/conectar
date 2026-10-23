require "test_helper"

class Ui::TextareaTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders the value as content with three rows by default" do
    render_inline(Ui::Textarea.new(name: "notes", value: "Call first"))

    assert_selector "textarea[name=notes][id=notes][rows='3']", text: "Call first"
  end

  test "rows and native attributes are passed on" do
    render_inline(Ui::Textarea.new(name: "notes", rows: 6, maxlength: 200, disabled: true))

    assert_selector "textarea[rows='6'][maxlength='200'][disabled]"
  end

  test "needs a name and refuses class" do
    assert_raises(ArgumentError) { Ui::Textarea.new }
    assert_raises(ArgumentError) { Ui::Textarea.new(name: "n", class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::TextareaPreview
  end
end
