require "test_helper"

class ContextRailTest < ViewComponent::TestCase
  test "kicker and text without cards, and only from xl" do
    render_inline(ContextRail.new(label: "Context")) { |rail| rail.with_block(title: "This account") { "Yours here" } }

    assert_selector "aside[aria-label=Context].hidden"
    assert_selector "aside.xl\\:block"
    assert_selector "aside h2.font-ui-mono.uppercase", text: "This account"
    assert_selector "aside h2 + div", text: "Yours here"
    assert_no_selector "aside .rounded-ui-lg"
  end

  test "a wide rail shows only from 1440 px" do
    render_inline(ContextRail.new(label: "Context", wide: true)) { |rail| rail.with_block(title: "Environment") { "acme" } }

    assert_selector "aside.hidden.min-\\[90rem\\]\\:block"
    assert_no_selector "aside.xl\\:block"
  end

  test "the shortcuts always close it" do
    render_inline(ContextRail.new(label: "Context", shortcuts_title: "Shortcuts", shortcuts: [ { keys: "⌘ K", label: "search" } ])) do |rail|
      rail.with_block(title: "First") { "Text" }
      rail.with_block(title: "Second") { "Text" }
    end

    assert_equal %w[First Second Shortcuts].map(&:upcase), page.all("aside h2").map { |title| title.text.upcase }
    assert_selector "aside li kbd", text: "⌘ K"
    assert_selector "aside li", text: "search"
  end

  test "declared shortcuts: the palette's and the keys the page declared before the rail" do
    view = vc_test_controller.view_context
    view.command_attributes("New table", shortcut: "N")
    view.command_attributes("New table", shortcut: "N")
    view.command_attributes("API reference")
    rail = Capybara.string(view.render(ContextRail.new(label: "Context", shortcuts_title: "Shortcuts", shortcuts: :declared)))

    assert_equal [ "⌘ K", "N" ], rail.all("aside li kbd").map(&:text)
    assert_equal [ "⌘ K Search or go to…", "N New table" ], rail.all("aside li").map { |item| item.text.squish }
    assert_raises(ArgumentError) { ContextRail.new(label: "A", shortcuts: :declared) }
  end

  test "needs a label, and a title for its shortcuts" do
    assert_raises(ArgumentError) { ContextRail.new(label: "") }
    assert_raises(ArgumentError) { ContextRail.new(label: "A", shortcuts: [ { keys: "K", label: "x" } ]) }
  end

  test "the previews render" do
    %w[ default empty loading error ].each do |scenario|
      render_preview(scenario, from: ContextRailPreview)
      assert_no_selector "[style]"
    end
  end
end
