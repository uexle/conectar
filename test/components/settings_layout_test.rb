require "test_helper"

class SettingsLayoutTest < ViewComponent::TestCase
  SECTIONS = [ { id: "profile", label: "Profile" }, { id: "security", label: "Security" } ].freeze

  test "one link per section, in order, anchored to its id" do
    render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", sections: SECTIONS)) { "Body" }

    assert_equal %w[#profile #security], page.all(".xl\\:block nav[aria-label=Sections] a").map { |link| link[:href] }
    assert_equal %w[Profile Security], page.all(".xl\\:block nav a").map(&:text)
    assert_selector "h1", text: "Ana Lima"
    assert_selector ".max-w-\\[720px\\]", text: "Body"
    # "On this page" from xl up, the tabs below it.
    assert_selector "div.hidden.xl\\:block > nav[aria-label=Sections]"
    assert_selector "div.xl\\:hidden nav[aria-label=Sections]"
  end

  test "a kicker names the navigation above the links" do
    I18n.with_locale(:"pt-BR") { render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", sections: SECTIONS)) { "Body" } }

    assert_selector "nav[aria-label=Sections] > p:first-child.uppercase", text: "Nesta página"
    assert_selector "nav[aria-label=Sections] > p + a"
  end

  test "the page is its own scroll, and each link scrolls inside it" do
    render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", sections: SECTIONS)) { "Body" }

    assert_selector "[data-controller=settings-nav].relative.overflow-y-auto" \
      "[data-action~='scroll->settings-nav#sync'][data-action~='resize@window->settings-nav#sync']" \
      "[data-action~='turbo:morph@document->settings-nav#sync']"
    assert_selector "nav a[data-settings-nav-target=link][data-action='settings-nav#go']", count: 2
    assert_selector "div.hidden.xl\\:block > nav.sticky.top-0"
    assert_includes PageColumns::COLUMNS, "xl:grid-cols-[260px_minmax(0,720px)_260px]"
  end

  test "the avatar and the description come with the header, and the rail after the content" do
    render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", avatar: "Ana Lima")) do |layout|
      layout.with_description { "ana@example.com" }
      layout.with_rail { "Rail" }
    end

    assert_selector "header [role=img][aria-label='Ana Lima']", text: "AL"
    assert_selector "header p", text: "ana@example.com"
    assert_text "Rail"
  end

  test "without sections there is no navigation, without an avatar no initials" do
    render_inline(SettingsLayout.new(title: "Settings", nav_label: "Sections")) { "Body" }

    assert_no_selector "nav"
    assert_no_selector "[role=img]"
  end

  test "needs a title and refuses classes" do
    assert_raises(ArgumentError) { SettingsLayout.new(title: "", nav_label: "Sections") }
    assert_raises(ArgumentError) { SettingsLayout.new(title: "A", nav_label: "") }
    assert_raises(ArgumentError) { SettingsLayout.new(title: "A", nav_label: "Sections", class: "x") }
  end

  test "the previews render" do
    %w[ default empty loading error ].each do |scenario|
      render_preview(scenario, from: SettingsLayoutPreview)
      assert_no_selector "[style]"
    end
  end

  # Which sections hide below xl is asserted on the pages (accounts and settings controller tests).
  test "below xl the sections are tabs, the first one current" do
    with_request_url("/dashboard/account", host: "conectar.localhost") do
      render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", sections: SECTIONS)) { "Body" }
    end

    assert_selector "div.xl\\:hidden nav[aria-label=Sections] a[href='/dashboard/account?section=profile'][aria-current=page]", text: "Profile"
    assert_selector "div.xl\\:hidden nav a[href='/dashboard/account?section=security']:not([aria-current])", text: "Security"
  end

  test "the tab in ?section= is the one shown, an unknown one falls back to the first" do
    with_request_url("/dashboard/account?section=security", host: "conectar.localhost") do
      render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", sections: SECTIONS)) { "Body" }
    end
    assert_selector "div.xl\\:hidden nav a[aria-current=page]", text: "Security"

    with_request_url("/dashboard/account?section=nope", host: "conectar.localhost") do
      render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", sections: SECTIONS)) { "Body" }
    end
    assert_selector "div.xl\\:hidden nav a[aria-current=page]", text: "Profile"
  end

  test "one section has no tabs, and the note shows only below xl" do
    render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", sections: SECTIONS.first(1))) do |layout|
      layout.with_note { "Whose account this is" }
      "Body"
    end

    assert_no_selector "div.xl\\:hidden nav"
    assert_selector "p.xl\\:hidden", text: "Whose account this is"
  end

  test "beside an avatar the note goes under the whole row, without one it stays in the title's column" do
    render_inline(SettingsLayout.new(title: "Ana Lima", avatar: "Ana Lima", nav_label: "Sections", sections: SECTIONS)) do |layout|
      layout.with_description { "ana@example.com" }
      layout.with_note { "Whose account this is" }
      "Body"
    end
    assert_selector "header > p.xl\\:hidden", text: "Whose account this is"
    assert_no_selector "header h1 ~ p.xl\\:hidden"

    render_inline(SettingsLayout.new(title: "Settings", nav_label: "Sections", sections: SECTIONS)) do |layout|
      layout.with_note { "What this page holds" }
      "Body"
    end
    assert_selector "header h1 ~ p.xl\\:hidden", text: "What this page holds"
  end
end
