require "test_helper"

class Ui::CodeInputTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "label_hidden keeps the name for a screen reader only" do
    render_inline(Ui::CodeInput.new(label: "Code", label_hidden: true))

    assert_selector "label.sr-only[for=code]", text: "Code"
  end

  test "renders one code field that works without JS and six hidden boxes" do
    render_inline(Ui::CodeInput.new(label: "Code"))

    assert_selector "[data-controller=ui--code-input]"
    assert_selector "label#code-label[for=code]", text: "Code"
    assert_selector "input#code[name=code][type=text][required][inputmode=numeric][autocomplete=one-time-code][maxlength='7']"
    assert_selector "input[name]", count: 1, visible: :all
    assert_selector "[role=group][hidden][aria-labelledby=code-label] input[inputmode=numeric]:not([name])", count: 6, visible: :all
  end

  test "each box says its position, in the locale" do
    render_inline(Ui::CodeInput.new(label: "Code"))
    assert_selector "input#code-1[aria-label='Digit 1 of 6']", visible: :all
    assert_selector "input#code-6[aria-label='Digit 6 of 6']", visible: :all

    I18n.with_locale(:"pt-BR") { render_inline(Ui::CodeInput.new(label: "Código")) }
    assert_selector "input#code-1[aria-label='Dígito 1 de 6']", visible: :all
  end

  test "only the first box takes the browser's one-time code" do
    render_inline(Ui::CodeInput.new(label: "Code"))

    assert_selector "input#code-1[autocomplete=one-time-code]", visible: :all
    assert_selector "input#code-2[autocomplete=off]", visible: :all
  end

  test "hint and error are linked from the field and the group, and the error marks the boxes" do
    render_inline(Ui::CodeInput.new(label: "Code", hint: "Six digits", error: "Invalid code"))

    assert_selector "p#code-hint", text: "Six digits"
    assert_selector "p#code-error.text-ui-danger", text: "Invalid code"
    assert_selector "input#code[aria-invalid=true][aria-describedby='code-hint code-error']"
    assert_selector "[role=group][aria-describedby='code-hint code-error']", visible: :all
    assert_selector "input[aria-invalid=true].aria-invalid\\:border-ui-danger", count: 7, visible: :all
  end

  test "takes another name and id, and autofocus" do
    render_inline(Ui::CodeInput.new(label: "Code", name: "token", id: "reauth_code", autofocus: true))

    assert_selector "input#reauth_code[name=token][autofocus]"
    assert_selector "input#reauth_code-1", visible: :all
  end

  test "refuses a missing label, class and style" do
    assert_raises(ArgumentError) { Ui::CodeInput.new(label: "") }
    assert_raises(ArgumentError) { Ui::CodeInput.new(label: "Code", class: "x") }
    assert_raises(ArgumentError) { Ui::CodeInput.new(label: "Code", style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::CodeInputPreview
  end
end
