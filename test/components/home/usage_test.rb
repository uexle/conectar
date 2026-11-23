require "test_helper"

class Home::UsageTest < ViewComponent::TestCase
  Row = Organizations::PlanUsage::Row

  test "a plan with a ceiling has one bar per row, warning from 80 %" do
    render_inline(Home::Usage.new(limited: true, rows: [ Row.new(:projects, 4, 5), Row.new(:tables, 3, 30), Row.new(:people, 1, 15) ]))

    assert_selector "progress", count: 3
    assert_text I18n.t("home_blocks.usage.of", count: 4, limit: 5)
    assert_text I18n.t("home_blocks.usage.tables_hint")
  end

  test "a plan without one shows only the counts" do
    render_inline(Home::Usage.new(limited: false, rows: [ Row.new(:projects, 9, 5), Row.new(:tables, 40, 30), Row.new(:people, 2, 15) ]))

    assert_no_selector "progress"
    assert_selector "dl dt", text: I18n.t("home_blocks.usage.tables")
    assert_selector "dl dd", text: "40"
  end
end
