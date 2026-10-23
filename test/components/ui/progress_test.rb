require "test_helper"

class Ui::ProgressTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders a progressbar with its range, value and label" do
    render_inline(Ui::Progress.new(label: "Importing orders", value: 65))

    assert_selector "div[role=progressbar][aria-label='Importing orders'][aria-valuemin='0'][aria-valuemax='100'][aria-valuenow='65']"
    assert_selector "span.tabular-nums", text: "65%"
    assert_selector "div[role=progressbar] > div.bg-ui-accent[style='width: 65%']"
  end

  test "computes the percentage from max" do
    render_inline(Ui::Progress.new(label: "Rows", value: 50, max: 200))

    assert_selector "div[aria-valuemax='200'][aria-valuenow='50']"
    assert_selector "span.tabular-nums", text: "25%"
  end

  test "is indeterminate without a value" do
    render_inline(Ui::Progress.new(label: "Preparing"))

    assert_selector "div[role=progressbar]:not([aria-valuenow])"
    assert_no_selector "span.tabular-nums"
    assert_selector "div[role=progressbar] > div.w-2\\/5"
  end

  test "danger tone fills with the danger token" do
    render_inline(Ui::Progress.new(label: "Failed", value: 40, tone: :danger))

    assert_selector "div[role=progressbar] > div.bg-ui-danger"
  end

  test "accepts the ends of the range" do
    render_inline(Ui::Progress.new(label: "Rows", value: 0))
    assert_selector "div[aria-valuenow='0']"
    assert_selector "span.tabular-nums", text: "0%"

    render_inline(Ui::Progress.new(label: "Rows", value: 100))
    assert_selector "div[aria-valuenow='100']"
  end

  test "refuses a value outside the range, a bad max, a tone outside the list and no label" do
    assert_raises(ArgumentError) { Ui::Progress.new(label: "x", value: -1) }
    assert_raises(ArgumentError) { Ui::Progress.new(label: "x", value: 101) }
    assert_raises(ArgumentError) { Ui::Progress.new(label: "x", value: 1, max: 0) }
    assert_raises(ArgumentError) { Ui::Progress.new(label: "x", tone: :success) }
    assert_raises(ArgumentError) { Ui::Progress.new(label: "") }
  end

  test "formats the percentage by locale" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::Progress.new(label: "Pedidos", value: 65)) }

    assert_selector "span.tabular-nums", text: "65%"
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Progress.new(label: "x", class: "y") }
    assert_raises(ArgumentError) { Ui::Progress.new(label: "x", style: "y") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::ProgressPreview
  end
end
