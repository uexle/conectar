require "test_helper"

class SettingsSectionTest < ViewComponent::TestCase
  test "the title names the section and the supporting line goes under it" do
    render_inline(SettingsSection.new(title: "Profile", description: "About you", id: "profile")) { "Body" }

    assert_selector "section#profile[aria-labelledby=profile-title]"
    assert_selector "h2#profile-title.text-ui-section.font-semibold", text: "Profile"
    assert_selector "header p", text: "About you"
    assert_text "Body"
    assert_no_selector "footer"
  end

  test "the actions sit on the title's line; the footer holds the note and the save" do
    render_inline(SettingsSection.new(title: "Security")) do |section|
      section.with_actions { "Top" }
      section.with_note { "A note" }
      section.with_footer { "Save" }
    end

    assert_selector "header", text: "Top"
    assert_selector "footer.flex-col.sm\\:flex-row p", text: "A note"
    # On a narrow screen the note goes over the actions and the actions stay on the right, as on desktop.
    assert_selector "footer > div.self-end.justify-end", text: "Save"
    assert_no_selector "footer.items-center:not(.sm\\:items-center)"
  end

  test "the footer is 56 px at least" do
    render_inline(SettingsSection.new(title: "Security")) { |section| section.with_footer { "Save" } }

    assert_selector "footer.min-h-14"
  end

  test "needs a title and refuses classes" do
    assert_raises(ArgumentError) { SettingsSection.new(title: "") }
    assert_raises(ArgumentError) { SettingsSection.new(title: "A", class: "x") }
  end

  test "the previews render" do
    %w[ default empty loading error ].each do |scenario|
      render_preview(scenario, from: SettingsSectionPreview)
      assert_no_selector "[style]"
    end
  end
end
