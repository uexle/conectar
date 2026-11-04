require "test_helper"

class Ui::TimestampTest < ViewComponent::TestCase
  include ComponentTestHelper

  NOW = Time.utc(2026, 10, 26, 14, 32)

  setup { travel_to NOW }

  test "renders an ISO 8601 datetime and the absolute title" do
    render_inline(Ui::Timestamp.new(time: NOW - 2.minutes))

    assert_selector "time[datetime='#{(NOW - 2.minutes).iso8601}'][title='2026-10-26 14:30']"
  end

  test "renders the past relative by locale" do
    render_inline(Ui::Timestamp.new(time: NOW - 2.minutes))
    assert_selector "time", text: "2 minutes ago"

    I18n.with_locale(:"pt-BR") { render_inline(Ui::Timestamp.new(time: NOW - 2.minutes)) }
    assert_selector "time", text: "há 2 minutos"
  end

  test "renders the future relative by locale" do
    render_inline(Ui::Timestamp.new(time: NOW + 2.minutes))
    assert_selector "time", text: "in 2 minutes"

    I18n.with_locale(:"pt-BR") { render_inline(Ui::Timestamp.new(time: NOW + 2.minutes)) }
    assert_selector "time", text: "em 2 minutos"
  end

  test "keeps the relative form at 7 days and switches to the date beyond" do
    render_inline(Ui::Timestamp.new(time: NOW - 7.days))
    assert_selector "time", text: "7 days ago"

    I18n.with_locale(:"pt-BR") { render_inline(Ui::Timestamp.new(time: NOW - 8.days)) }
    assert_selector "time", text: "18/10/2026", exact_text: true
  end

  test "absolute format shows the full date" do
    render_inline(Ui::Timestamp.new(time: NOW - 2.minutes, format: :absolute))

    assert_selector "time", text: "2026-10-26 14:30", exact_text: true
  end

  test "renders nothing without a time" do
    render_inline(Ui::Timestamp.new(time: nil))

    assert_no_selector "time"
  end

  test "refuses a format outside the list" do
    assert_raises(ArgumentError) { Ui::Timestamp.new(time: NOW, format: :short) }
  end
  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Timestamp.new(time: Time.current, class: "x") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::TimestampPreview
  end
end
