require "test_helper"

class Ui::SectionTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders a section labelled by its h2" do
    render_inline(Ui::Section.new(title: "Members", description: "People with access.")) { "Body" }

    heading = page.find("h2", text: "Members")
    assert_selector "section[aria-labelledby='#{heading[:id]}']"
    assert_selector "p", text: "People with access."
    assert_text "Body"
  end

  test "renders the actions slot beside the title" do
    render_inline(Ui::Section.new(title: "Members")) { |section| section.with_actions { "Invite" } }

    assert_selector "section div", text: "Invite"
  end

  test "renders no actions area without actions" do
    render_inline(Ui::Section.new(title: "Members")) { "Body" }

    assert_no_selector ".shrink-0"
  end

  test "has no background or border" do
    render_inline(Ui::Section.new(title: "Members"))

    assert_no_selector "section[class*=bg-]"
    assert_no_selector "section[class*=border]"
  end

  test "uses the heading level asked for" do
    render_inline(Ui::Section.new(title: "Members", level: 3))

    assert_selector "h3", text: "Members"
    assert_raises(ArgumentError) { Ui::Section.new(title: "x", level: 1) }
  end

  test "builds the title id from the id given" do
    render_inline(Ui::Section.new(title: "Members", id: "members"))

    assert_selector "section#members[aria-labelledby=members-title] h2#members-title"
  end

  test "refuses a missing title" do
    assert_raises(ArgumentError) { Ui::Section.new(title: "") }
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::Section.new(title: "x", class: "y") }
    assert_raises(ArgumentError) { Ui::Section.new(title: "x", style: "y") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::SectionPreview
  end
end
