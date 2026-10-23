require "test_helper"

class Ui::DateInputTest < ViewComponent::TestCase
  include ComponentTestHelper

  Task = Struct.new(:due, keyword_init: true)

  def visible = page.find("input[type=text]")
  def hidden = page.find("input[type=hidden]", visible: :all)

  test "in pt-BR the visible text is dd/mm/yyyy with its placeholder and the hidden one is ISO" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::DateInput.new(name: "task[due]", value: Date.new(2026, 10, 18))) }

    assert_equal "18/10/2026", visible[:value]
    assert_equal "dd/mm/aaaa", visible[:placeholder]
    assert_equal "2026-10-18", hidden[:value]
    assert_equal "task[due]", hidden[:name]
    assert_equal "task_due", visible[:id]
    assert_equal "numeric", visible[:inputmode]
    assert_equal "10", visible[:maxlength]
    assert_no_selector "input[type=text][name]"
  end

  test "in en the visible text is ISO" do
    render_inline(Ui::DateInput.new(name: "due", value: Date.new(2026, 10, 18)))

    assert_equal "2026-10-18", visible[:value]
    assert_equal "yyyy-mm-dd", visible[:placeholder]
  end

  test "an ISO string is accepted and an explicit placeholder wins" do
    render_inline(Ui::DateInput.new(name: "due", value: "2026-10-18", placeholder: "pick"))

    assert_equal "2026-10-18", hidden[:value]
    assert_equal "pick", visible[:placeholder]
  end

  test "a string that is not ISO raises" do
    assert_raises(ArgumentError) { Ui::DateInput.new(name: "due", value: "18/10/2026") }
    assert_raises(ArgumentError) { Ui::DateInput.new(name: "due", value: "2026-02-31") }
  end

  test "with a form the name and the value come from the builder and the object" do
    form = ActionView::Helpers::FormBuilder.new(:task, Task.new(due: Date.new(2026, 1, 2)), ActionView::Base.empty, {})
    render_inline(Ui::DateInput.new(form:, attribute: :due))

    assert_equal "task[due]", hidden[:name]
    assert_equal "2026-01-02", hidden[:value]
  end

  test "no value leaves both empty" do
    render_inline(Ui::DateInput.new(name: "due"))

    assert_nil visible[:value]
    assert_equal "", hidden[:value].to_s
  end

  test "hands the controller the locale format and message" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::DateInput.new(name: "due")) }

    root = page.find("[data-controller='ui--date-input']")
    assert_equal "%d/%m/%Y", root["data-ui--date-input-format-value"]
    assert_equal "Informe uma data válida", root["data-ui--date-input-invalid-value"]
  end

  test "refuses a locale format it cannot mask" do
    I18n.t("date.formats.default") # load the files first, so the stub is not overwritten
    I18n.backend.store_translations(:en, date: { formats: { default: "%d %b %Y" } })
    assert_raises(ArgumentError) { Ui::DateInput.new(name: "due") }
  ensure
    I18n.backend.store_translations(:en, date: { formats: { default: "%Y-%m-%d" } })
  end

  test "refuses class and needs a name" do
    assert_raises(ArgumentError) { Ui::DateInput.new(name: "d", class: "x") }
    assert_raises(ArgumentError) { Ui::DateInput.new }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::DateInputPreview
  end
end
