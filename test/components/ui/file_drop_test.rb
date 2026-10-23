require "test_helper"

class Ui::FileDropTest < ViewComponent::TestCase
  include ComponentTestHelper

  Attachment = Struct.new(:filename) { def attached? = true }
  Contract = Struct.new(:document, keyword_init: true)

  test "renders a file input with name, id and accept inside the controller, and a label for it" do
    render_inline(Ui::FileDrop.new(name: "doc[file]", accept: "application/pdf"))

    assert_selector "[data-controller='ui--file-drop'] input[type=file][name='doc[file]'][id=doc_file][accept='application/pdf']"
    assert_selector "label[for=doc_file]", text: "Drag a file or click to choose"
  end

  test "the prompt follows the locale" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::FileDrop.new(name: "doc")) }

    assert_selector "label[for=doc]", text: "Arraste um arquivo ou clique para escolher"
  end

  test "with a form it uses the builder name and shows the current attachment" do
    form = ActionView::Helpers::FormBuilder.new(:contract, Contract.new(document: Attachment.new("contract.pdf")), ActionView::Base.empty, {})
    I18n.with_locale(:"pt-BR") { render_inline(Ui::FileDrop.new(form:, attribute: :document)) }

    assert_selector "input[type=file][name='contract[document]'][id=contract_document]"
    assert_text "Atual: contract.pdf"
  end

  test "without a form current: names the current file" do
    render_inline(Ui::FileDrop.new(name: "doc", current: "a.pdf"))

    assert_text "Current: a.pdf"
  end

  test "no current text without an attachment" do
    form = ActionView::Helpers::FormBuilder.new(:contract, Contract.new, ActionView::Base.empty, {})
    render_inline(Ui::FileDrop.new(form:, attribute: :document))

    assert_no_text "Current:"
  end

  test "disabled and aria go to the input" do
    render_inline(Ui::FileDrop.new(name: "doc", disabled: true, required: true, aria: { invalid: true }))

    assert_selector "input[type=file][disabled][required][aria-invalid=true]"
  end

  test "needs a name and refuses class" do
    assert_raises(ArgumentError) { Ui::FileDrop.new }
    assert_raises(ArgumentError) { Ui::FileDrop.new(name: "d", class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::FileDropPreview
  end
end
