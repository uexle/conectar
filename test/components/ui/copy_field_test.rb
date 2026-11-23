require "test_helper"

class Ui::CopyFieldTest < ViewComponent::TestCase
  include ComponentTestHelper


  test "renders a readonly input, a named button, the controller and a status region" do
    render_inline(Ui::CopyField.new(value: "https://x.test/api", label: "endpoint"))

    assert_selector "input[readonly][value='https://x.test/api'][aria-label=endpoint]"
    assert_selector "button[aria-label='Copy endpoint']"
    assert_selector "div[data-controller=clipboard][data-clipboard-text-value='https://x.test/api']"
    assert_selector "[role=status][aria-live=polite]", visible: :all
  end

  test "passes command attributes to the button that copies" do
    render_inline(Ui::CopyField.new(value: "https://x.test", label: "address", button_html: { data: { command: "Copy address" } }))

    assert_selector "button[data-command='Copy address'][data-action='clipboard#copy']"
    assert_no_selector "div[data-command]"
  end

  test "names the button in pt-BR" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::CopyField.new(value: "x", label: "endpoint")) }

    assert_selector "button[aria-label='Copiar endpoint']"
  end

  test "disables the button but not the input" do
    render_inline(Ui::CopyField.new(value: "x", label: "endpoint", disabled: true))

    assert_selector "button[disabled]"
    assert_no_selector "input[disabled]"
  end

  test "requires a value and a label" do
    assert_raises(ArgumentError) { Ui::CopyField.new(value: "", label: "endpoint") }
    assert_raises(ArgumentError) { Ui::CopyField.new(value: "x", label: "") }
  end
  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::CopyField.new(value: "x", label: "y", style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::CopyFieldPreview
  end
end
