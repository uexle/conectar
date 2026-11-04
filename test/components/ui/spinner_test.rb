require "test_helper"

class Ui::SpinnerTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "is a status with a hidden ring and a screen reader label" do
    render_inline(Ui::Spinner.new)

    assert_selector "span[role=status] > span[aria-hidden=true]"
    assert_selector "span[role=status] > span.sr-only", text: "Loading"
    assert_selector "span.motion-safe\\:animate-spin"
  end

  test "uses the label given" do
    render_inline(Ui::Spinner.new(label: "Importing orders"))

    assert_selector "span.sr-only", text: "Importing orders"
  end

  test "reads the default label in pt-BR" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::Spinner.new) }

    assert_selector "span.sr-only", text: "Carregando"
  end

  test "has three sizes and refuses another" do
    %i[sm md lg].each { |size| render_inline(Ui::Spinner.new(size:)) }
    assert_raises(ArgumentError) { Ui::Spinner.new(size: :xl) }
  end

  test "refuses an empty or false label" do
    assert_raises(ArgumentError) { Ui::Spinner.new(label: "") }
    assert_raises(ArgumentError) { Ui::Spinner.new(label: false) }
  end

  test "passes html attributes to the root" do
    render_inline(Ui::Spinner.new(id: "busy", data: { turbo_temporary: true }))

    assert_selector "span#busy[role=status][data-turbo-temporary]"
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Spinner.new(class: "x") }
    assert_raises(ArgumentError) { Ui::Spinner.new(style: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::SpinnerPreview
  end
end
