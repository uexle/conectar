require "test_helper"

class Ui::ProgressTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "detail replaces the percentage, hint goes under the bar and warning colors the fill" do
    render_inline(Ui::Progress.new(label: "Tables", value: 27, max: 30, tone: :warning, detail: "27 of 30", hint: "N:N do not count"))

    assert_selector "span.tabular-nums", text: "27 of 30"
    assert_selector "progress + p", text: "N:N do not count"
    assert_selector "progress.\\[\\&\\:\\:-webkit-progress-value\\]\\:bg-ui-warning"
  end

  test "the label and the number are marked for a script that moves the bar" do
    render_inline(Ui::Progress.new(label: "Importing orders", value: 65))

    assert_selector "[data-progress-part=label]", text: "Importing orders"
    assert_selector "[data-progress-part=value]", text: "65%"
    render_inline(Ui::Progress.new(label: "Importing orders"))
    assert_no_selector "[data-progress-part=value]"
  end

  test "renders a progressbar with its range, value and label" do
    render_inline(Ui::Progress.new(label: "Importing orders", value: 65))

    assert_selector "progress[aria-label='Importing orders'][max='100'][value='65']"
    assert_selector "span.tabular-nums", text: "65%"
    assert_selector "progress.\\[\\&\\:\\:-webkit-progress-value\\]\\:bg-ui-accent"
    assert_no_selector "[style]"
  end

  test "the fill eases to a new width and holds still with reduced motion" do
    render_inline(Ui::Progress.new(label: "Importing orders", value: 65))

    assert_selector "progress.\\[\\&\\:\\:-webkit-progress-value\\]\\:transition-\\[width\\]"
    assert_selector "progress.\\[\\&\\:\\:-moz-progress-bar\\]\\:transition-\\[width\\]"
    assert_selector "progress.motion-reduce\\:\\[\\&\\:\\:-webkit-progress-value\\]\\:transition-none"
  end

  test "computes the percentage from max" do
    render_inline(Ui::Progress.new(label: "Rows", value: 50, max: 200))

    assert_selector "progress[max='200'][value='50']"
    assert_selector "span.tabular-nums", text: "25%"
  end

  test "is indeterminate without a value" do
    render_inline(Ui::Progress.new(label: "Preparing"))

    assert_selector "progress[aria-label='Preparing']:not([value])"
    assert_no_selector "span.tabular-nums"
  end

  test "danger tone fills with the danger token" do
    render_inline(Ui::Progress.new(label: "Failed", value: 40, tone: :danger))

    assert_selector "progress.\\[\\&\\:\\:-webkit-progress-value\\]\\:bg-ui-danger"
  end

  test "accepts the ends of the range" do
    render_inline(Ui::Progress.new(label: "Rows", value: 0))
    assert_selector "progress[value='0']"
    assert_selector "span.tabular-nums", text: "0%"

    render_inline(Ui::Progress.new(label: "Rows", value: 100))
    assert_selector "progress[value='100']"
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
