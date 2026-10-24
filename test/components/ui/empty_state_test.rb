require "test_helper"

class Ui::EmptyStateTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders the title as an h2 and the description" do
    render_inline(Ui::EmptyState.new(title: "No suppliers yet", description: "Import a spreadsheet."))

    assert_selector "h2", text: "No suppliers yet"
    assert_selector "p", text: "Import a spreadsheet."
  end

  test "uses the heading level asked for" do
    render_inline(Ui::EmptyState.new(title: "Nothing", level: 3))

    assert_selector "h3", text: "Nothing"
    assert_raises(ArgumentError) { Ui::EmptyState.new(title: "x", level: 5) }
  end

  test "is the page heading of an error page at level 1" do
    render_inline(Ui::EmptyState.new(title: "Page not found", level: 1))

    assert_selector "h1", text: "Page not found"
  end

  test "renders the actions as a default and a secondary button" do
    render_inline(Ui::EmptyState.new(title: "No suppliers yet")) do |state|
      state.with_primary_action(href: "/import") { "Import spreadsheet" }
      state.with_secondary_action(href: "/new") { "Create supplier" }
    end

    assert_selector "a[href='/import'].bg-ui-text", text: "Import spreadsheet"
    assert_selector "a[href='/new'].bg-ui-surface", text: "Create supplier"
  end

  test "renders no actions area without actions" do
    render_inline(Ui::EmptyState.new(title: "Nothing"))

    assert_no_selector "a"
    assert_no_selector "button"
  end

  test "refuses a secondary action without the primary one" do
    assert_raises(ArgumentError) do
      render_inline(Ui::EmptyState.new(title: "Nothing")) { |state| state.with_secondary_action(href: "/new") { "Create" } }
    end
  end

  test "renders a duotone icon hidden from screen readers" do
    render_inline(Ui::EmptyState.new(title: "Nothing", icon: "users-three"))

    assert_selector "svg[aria-hidden=true]"
  end

  test "refuses a missing title" do
    assert_raises(ArgumentError) { Ui::EmptyState.new(title: "") }
  end

  test "only the action buttons are focusable" do
    render_inline(Ui::EmptyState.new(title: "Nothing")) { |state| state.with_primary_action(href: "/x") { "Go" } }

    assert_selector "a, button, [tabindex]", count: 1
  end

  test "refuses class and style from outside" do
    assert_raises(ArgumentError) { Ui::EmptyState.new(title: "x", class: "y") }
    assert_raises(ArgumentError) { Ui::EmptyState.new(title: "x", style: "y") }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::EmptyStatePreview
  end
end
