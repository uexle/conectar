require "test_helper"

class SettingsLayoutTest < ViewComponent::TestCase
  SECTIONS = [ { id: "profile", label: "Profile" }, { id: "security", label: "Security" } ].freeze

  test "one link per section, in order, anchored to its id" do
    render_inline(SettingsLayout.new(title: "Ana Lima", nav_label: "Sections", sections: SECTIONS)) { "Body" }

    assert_equal %w[#profile #security], page.all("nav[aria-label=Sections] a").map { |link| link[:href] }
    assert_equal %w[Profile Security], page.all("nav a").map(&:text)
    assert_selector "h1", text: "Ana Lima"
    assert_selector ".max-w-\\[720px\\]", text: "Body"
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
end
