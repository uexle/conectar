require "test_helper"

class ActivityFeedTest < ViewComponent::TestCase
  test "groups by the application day and opens the selected event in the standard panel" do
    travel_to Time.zone.local(2026, 11, 4, 12) do
      render_preview(:default, from: ActivityFeedPreview)
      @page = nil

      assert_selector "section[aria-label='Today · 2026-11-04']"
      assert_selector "section[aria-label='Yesterday · 2026-11-03']"
      assert_selector "li[data-record-id='2'][aria-current=true] a[href='/audit?record=2'][data-turbo-frame=record_panel][data-turbo-action=advance]"
      assert_selector "li[data-record-id='1']:not([aria-current]) [role=img][aria-label=Denied]"
      assert_selector "li [role=img]", count: 2
      assert_no_selector "li .sr-only"
      assert_no_selector "li span", text: /Denied|Success/
      assert_selector "time[datetime]", count: 2
    end
  end

  test "day grouping uses the application time zone, not the UTC date" do
    Time.use_zone("Brasilia") do
      at = Time.utc(2026, 11, 4, 1)
      row = { id: 1, at:, text: "Event", source: "web", outcome: "success", outcome_label: "Success", url: "/audit?record=1" }
      render_inline(ActivityFeed.new(rows: [ row ]))
      assert_selector "section[aria-label$='2026-11-03']"
      assert_selector "time", text: "22:00"
    end
  end

  test "the Portuguese feed uses the date format available in the application" do
    I18n.with_locale(:"pt-BR") do
      travel_to Time.zone.local(2026, 11, 4, 12) do
        render_preview(:default, from: ActivityFeedPreview)
        @page = nil
        assert_selector "section[aria-label='Hoje · 04/11/2026']"
        assert_selector "time[title='04/11/2026 12:00']"
      end
    end
  end

  test "mail, empty, loading and error previews render without actor data" do
    { emails: "ana@example.com", empty: "No activity yet", loading: "Loading", error: "Could not load activity" }.each do |name, text|
      render_preview(name, from: ActivityFeedPreview)
      @page = nil
      assert_text text
    end
    assert_selector "a[href='/audit']", text: "Try again"
  end

  test "loading draws a day of rows in the shape of the real ones" do
    render_inline(ActivityFeed.new(rows: [], state: :loading))

    assert_selector "[aria-busy=true][aria-label='Loading activity'] ol li", count: 6
    # Time, the place of the outcome dot, text and source, as a real row.
    assert_selector "ol li > div + span:empty + div + div:last-child", count: 6
  end
end
