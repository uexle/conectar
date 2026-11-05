require "test_helper"

class DetailPanelTest < ViewComponent::TestCase
  test "beside the list: the bar with arrows, open in page and close, the header, sections and the risky action last" do
    render_preview(:default, from: DetailPanelPreview)
    @page = nil

    assert_selector "section[data-record-panel-target=panel][data-record-id='2'][data-key=detail-2][aria-labelledby=detail-panel-title]"
    assert_selector "header kbd", text: "↑"
    assert_selector "header a[href='/users/2'][data-turbo-frame=_top]", text: "Open in its own page"
    assert_selector "header a[href='/users'][aria-label='Close panel'][data-turbo-frame=record_panel][data-turbo-action=advance][data-record-panel-target=close]"
    assert_selector "h2#detail-panel-title[data-record-panel-target=title]", text: "Rafael Lima"
    assert_selector "h2 + p", text: "rafael@acme.example"
    assert_selector "button", text: "Edit"
    assert_selector "section h3", text: "What they can do"
    assert_selector "section a[href='/roles'][data-turbo-frame=_top]", text: "See roles"
    assert_selector "div", text: /Password\s*Set/
    assert_selector "button", text: "Remove from the environment"
    assert_text "Ends the sessions and takes them out of the groups."
  end

  test "a sealed record carries the keyhole by the title, with its name and no text" do
    render_inline DetailPanel.new(id: 1, title: "Owner", seal: "Protected", close_url: "/roles")
    assert_selector "h2#detail-panel-title [role=img][aria-label=Protected]"
    assert_selector "h2", text: "Owner", exact_text: true
  end

  test "on its own page there is no bar" do
    render_preview(:empty, from: DetailPanelPreview)
    @page = nil

    assert_no_selector "header kbd"
    assert_no_text "Open in its own page"
    assert_selector "h2", text: "Rafael Lima"
  end

  test "facts can omit dividers while keeping long values within the panel" do
    render_inline(DetailPanel::Fact.new(term: "Owner", divider: false)) { "long@example.test" }
    assert_no_selector "div.border-b"
    assert_selector "span.break-words", text: "long@example.test"
  end

  test "refuses an unknown surface" do
    assert_raises(ArgumentError) { DetailPanel.new(id: 1, title: "X", close_url: "/", surface: :modal) }
  end

  test "the loading and error previews render" do
    render_preview(:loading, from: DetailPanelPreview)
    @page = nil
    assert_selector "[aria-busy=true]"

    render_preview(:error, from: DetailPanelPreview)
    @page = nil
    assert_selector "[role=alert]", text: "Could not open the record"
  end
end
