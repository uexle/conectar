require "test_helper"

class Ui::NumberInputTest < ViewComponent::TestCase
  include ComponentTestHelper

  Product = Struct.new(:price, keyword_init: true)

  def visible = page.find("input[type=text]")
  def hidden = page.find("input[type=hidden]", visible: :all)

  test "decimal in pt-BR shows the locale format and keeps the canonical value hidden" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::NumberInput.new(name: "price", value: BigDecimal("1240.5"))) }

    assert_equal "1.240,5", visible[:value]
    assert_equal "1240.5", hidden[:value]
  end

  test "currency in pt-BR shows R$ and two places" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::NumberInput.new(name: "price", format: :currency, value: BigDecimal("1240.5"))) }

    assert_equal "R$ 1.240,50", visible[:value]
    assert_equal "1240.50", hidden[:value]
  end

  test "in en the formats are the default ones" do
    render_inline(Ui::NumberInput.new(name: "a", value: BigDecimal("1240.5")))
    assert_equal "1,240.5", visible[:value]

    render_inline(Ui::NumberInput.new(name: "b", format: :currency, value: BigDecimal("1240.5")))
    assert_equal "$1,240.00".sub("00", "50"), visible[:value]
    assert_equal "1240.50", hidden[:value]
  end

  test "the visible input has the id and no name, the hidden one has the name" do
    render_inline(Ui::NumberInput.new(name: "user[price]", value: "3"))

    assert_selector "input[type=text][id=user_price][inputmode=decimal]"
    assert_no_selector "input[type=text][name]"
    assert_selector "input[type=hidden][name='user[price]']", visible: :all
  end

  test "with a form the name and the value come from the builder and the object" do
    form = ActionView::Helpers::FormBuilder.new(:user, Product.new(price: BigDecimal("12.25")), ActionView::Base.empty, {})
    render_inline(Ui::NumberInput.new(form:, attribute: :price))

    assert_equal "user[price]", hidden[:name]
    assert_equal "12.25", hidden[:value]
    assert_equal "user_price", visible[:id]
  end

  test "a nil value leaves both empty" do
    render_inline(Ui::NumberInput.new(name: "price"))

    assert_equal "", visible[:value].to_s
    assert_equal "", hidden[:value].to_s
  end

  test "a precision sets the decimal places" do
    render_inline(Ui::NumberInput.new(name: "p", value: "2", precision: 3))

    assert_equal "2.000", visible[:value]
    assert_equal "2.000", hidden[:value]
  end

  test "hands the controller the locale separators, format and message" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::NumberInput.new(name: "price", format: :currency)) }

    root = page.find("[data-controller='ui--number-input']")
    assert_equal ",", root["data-ui--number-input-decimal-value"]
    assert_equal ".", root["data-ui--number-input-delimiter-value"]
    assert_equal "currency", root["data-ui--number-input-format-value"]
    assert_equal "2", root["data-ui--number-input-precision-value"]
    assert_equal "R$", root["data-ui--number-input-unit-value"]
    assert_equal "%u %n", root["data-ui--number-input-unit-format-value"]
    assert_equal "Informe um número válido", root["data-ui--number-input-invalid-value"]
  end

  test "refuses an unknown format, a bad value and class" do
    assert_raises(ArgumentError) { Ui::NumberInput.new(name: "p", format: :percent) }
    assert_raises(ArgumentError) { Ui::NumberInput.new(name: "p", value: "abc") }
    assert_raises(ArgumentError) { Ui::NumberInput.new(name: "p", class: "x") }
    assert_raises(ArgumentError) { Ui::NumberInput.new }
  end

  test "aria and disabled go to the visible input" do
    render_inline(Ui::NumberInput.new(name: "p", disabled: true, aria: { invalid: true }))

    assert_selector "input[type=text][disabled][aria-invalid=true]"
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::NumberInputPreview
  end
end
