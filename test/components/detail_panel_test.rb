require "test_helper"

class DetailPanelTest < ViewComponent::TestCase
  test "beside the list: the bar with arrows, open in page and close, the header, sections and the risky action last" do
    render_preview(:default, from: DetailPanelPreview)
    @page = nil

    assert_selector "section[data-record-panel-target=panel][data-record-id='2'][data-key=detail-2][aria-labelledby=detail-panel-title]"
    assert_selector "header kbd", text: "↑"
    assert_link "Open", href: "/users/2", exact: true
    assert_selector "header a[data-turbo-frame=_top].bg-transparent:has(svg[aria-hidden=true]) + a[aria-label='Close panel']"
    assert_selector "header a[href='/users'][aria-label='Close panel'][data-turbo-frame=record_panel][data-turbo-action=advance][data-record-panel-target=close]"
    assert_selector "h2#detail-panel-title[data-record-panel-target=title]", text: "Rafael Lima"
    assert_selector "h2 + p", text: "rafael@acme.example"
    assert_selector "button", text: "Edit"
    assert_selector "section h3", text: "What they can do"
    assert_selector "section a[href='/roles'][data-turbo-frame=_top]", text: "See roles"
    assert_selector "div", text: /Password\s*Set/
    assert_selector "button", text: "Remove"
    assert_text "Ends the sessions and takes them out of the groups."
  end

  test "the bar names the kind in a mono kicker on the left; the title is 20/600 with 16 and then 20 at the sides" do
    render_preview(:default, from: DetailPanelPreview)
    @page = nil

    assert_selector "header > p.font-ui-mono.uppercase:first-child", text: "Person"
    assert_selector "header > p + div kbd", text: "↑"
    assert_selector "h2#detail-panel-title.text-ui-page"
    assert_selector "div.px-4.py-5.sm\\:px-5 h2#detail-panel-title"
  end

  test "refuses a kind it cannot name" do
    assert_raises(ArgumentError) { DetailPanel.new(kind: :invoice, id: 1, title: "X", close_url: "/") }
  end

  test "a sealed record carries the keyhole by the title, with its name and no text" do
    render_inline DetailPanel.new(kind: :person, id: 1, title: "Owner", seal: "Protected", close_url: "/roles")
    assert_selector "h2#detail-panel-title [role=img][aria-label=Protected]"
    assert_selector "h2", text: "Owner", exact_text: true
  end

  test "on its own page there is no bar" do
    render_preview(:empty, from: DetailPanelPreview)
    @page = nil

    assert_no_selector "header kbd"
    assert_no_link "Open", exact: true
    assert_selector "h2", text: "Rafael Lima"
  end

  test "the frame of a page lists the shortcut from its own action" do
    render_inline(DetailPanel.new(kind: :person, id: 1, title: "Ana", close_url: "/x", surface: :page)) do |panel|
      panel.with_actions { panel.helpers.tag.button("Edit", **panel.helpers.command_attributes("Edit", shortcut: "E")) }
      panel.with_section(title: "Access", key: "access") { "Access details" }
    end

    assert_selector "aside kbd", text: "E"
    assert_selector "aside", text: "Edit"
  end

  test "the bar is 48 px with 16 of padding and the panel has no footer" do
    render_preview(:default, from: DetailPanelPreview)
    @page = nil

    assert_selector "section > header.h-12.px-4"
    assert_no_selector "section footer"
  end

  test "the editor actions sit on the title's line, on the right" do
    render_inline(DetailPanel.new(kind: :person, id: 1, title: "Ana", close_url: "/x", surface: :page)) { |panel| panel.with_actions { "Edit" } }

    assert_selector "div.items-start > div.shrink-0", text: "Edit"
    assert_selector "div.items-start > div.flex-1 h2", text: "Ana"
  end

  test "a fact is one measure: 44 px, a 128 px term and a hairline between lines, none after the last" do
    render_inline(DetailPanel::Fact.new(term: "Since")) { "Today" }

    assert_selector "div.min-h-11.border-b.last\\:border-b-0 > span.w-32", text: "Since"
    assert_raises(ArgumentError) { DetailPanel::Fact.new(term: "X", compact: true) }
  end

  test "the danger zone is a row: the button on the left, the note in the next column" do
    render_inline(DetailPanel::DangerZone.new(note: "Why it is off")) { "Button" }

    assert_selector "div.grid.grid-cols-\\[auto_1fr\\].border-t.pt-4", text: "Button"
    assert_selector "div.grid > p.text-ui-text-2", text: "Why it is off"
  end

  test "a note is running text, 13 text-2" do
    render_inline(DetailPanel::Note.new(text: "Nothing yet"))
    assert_selector "p.text-ui-cell.text-ui-text-2", text: "Nothing yet"
  end

  test "facts can omit dividers while keeping long values within the panel" do
    render_inline(DetailPanel::Fact.new(term: "Owner", divider: false)) { "long@example.test" }
    assert_no_selector "div.border-b"
    assert_selector "span.break-words", text: "long@example.test"
  end

  test "refuses an unknown surface" do
    assert_raises(ArgumentError) { DetailPanel.new(kind: :person, id: 1, title: "X", close_url: "/", surface: :modal) }
  end

  test "the loading and error previews render" do
    render_preview(:loading, from: DetailPanelPreview)
    @page = nil
    assert_selector "[aria-busy=true]"

    render_preview(:error, from: DetailPanelPreview)
    @page = nil
    assert_selector "[role=alert]", text: "Could not open the record"
  end

  test "in the panel, two sections or more are tabs while it takes the screen (below lg): links to ?section=, the first current" do
    with_request_url("/organizations/1?tab=all", host: "admin.conectar.localhost") do
      render_inline(DetailPanel.new(kind: :organization, id: 1, title: "Acme", close_url: "/staff/organizations")) do |panel|
        panel.with_section(title: "Details", key: "details") { "Facts" }
        panel.with_section(title: "Audit", key: "audit", count: 3) { "Events" }
      end
    end

    assert_selector "div.lg\\:hidden nav[aria-label='Sections of Acme'] a[href='/organizations/1?section=details&tab=all'][aria-current=page][data-turbo-frame=record_panel]", text: "Details"
    assert_selector "div.lg\\:hidden nav a[href='/organizations/1?section=audit&tab=all']", text: /Audit\s+3/
    assert_no_selector "section.max-lg\\:hidden[aria-labelledby=detail-section-details]"
    assert_selector "section.max-lg\\:hidden[aria-labelledby=detail-section-audit]", text: "Events"
    # The tab already says the title: below lg it is left to screen readers (the whole line, without a link).
    assert_selector ".max-lg\\:sr-only > h3", text: "Details"
  end

  test "the section in ?section= is current; one section has no tabs" do
    with_request_url("/organizations/1?section=audit", host: "admin.conectar.localhost") do
      render_inline(DetailPanel.new(kind: :person, id: 1, title: "Acme", close_url: "/", surface: :page)) do |panel|
        panel.with_section(title: "Details", key: "details") { "Facts" }
        panel.with_section(title: "Audit", key: "audit") { "Events" }
      end
    end
    assert_selector "nav.sticky a[href='#detail-details']", text: "Details"
    assert_selector "nav.sticky a[href='#detail-audit']", text: "Audit"
    assert_selector "section#detail-audit", text: "Events"
    assert_selector "aside[aria-label='Page context'] kbd", text: "⌘ K"
    assert_selector "div.xl\\:hidden nav a[aria-current=page]:not([data-turbo-frame])", text: "Audit"
    assert_selector "section.max-w-\\[720px\\]"
    assert_selector "section.max-xl\\:hidden[aria-labelledby=detail-section-details]"

    render_inline(DetailPanel.new(kind: :person, id: 1, title: "Acme", close_url: "/")) { |panel| panel.with_section(title: "Details", key: "details") { "Facts" } }
    assert_no_selector "nav[aria-label='Sections of Acme']"
    assert_no_selector "h3.max-lg\\:sr-only"
  end

  test "on its own page, below xl the risky action sits only on the Details tab, whatever its place" do
    sheet = lambda do |panel|
      panel.with_section(title: "Details", key: "details") { "Facts" }
      panel.with_section(title: "Groups", key: "groups") { "Chips" }
      panel.with_danger_zone(note: "Gone for good") { "Delete" }
    end
    with_request_url("/projects/1", host: "acme.conectar.localhost") { render_inline(DetailPanel.new(kind: :person, id: 1, title: "Shop", close_url: "/", surface: :page), &sheet) }
    assert_selector "div:not(.max-xl\\:hidden) > div.border-t", text: "Gone for good"

    with_request_url("/projects/1?section=groups", host: "acme.conectar.localhost") { render_inline(DetailPanel.new(kind: :person, id: 1, title: "Shop", close_url: "/", surface: :page), &sheet) }
    assert_selector "div.max-xl\\:hidden > div.border-t", text: "Gone for good"
  end
end
