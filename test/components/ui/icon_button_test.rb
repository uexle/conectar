require "test_helper"

class Ui::IconButtonTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "label is the accessible name and the icon is hidden" do
    render_inline(Ui::IconButton.new(icon: "trash", label: "Delete"))

    assert_selector "button[type=button][aria-label=Delete] svg[aria-hidden=true]"
  end

  test "requires a label" do
    assert_raises(ArgumentError) { Ui::IconButton.new(icon: "trash", label: "") }
    assert_raises(ArgumentError) { Ui::IconButton.new(icon: "trash", label: nil) }
  end

  test "refuses class and a variant outside the list" do
    assert_raises(ArgumentError) { Ui::IconButton.new(icon: "trash", label: "Delete", class: "x") }
    assert_raises(ArgumentError) { Ui::IconButton.new(icon: "trash", label: "Delete", variant: :primary) }
  end

  test "renders a link, loading and disabled like the button" do
    render_inline(Ui::IconButton.new(icon: "copy", label: "Copy", href: "/x"))
    assert_selector "a[href='/x'][aria-label=Copy]"

    render_inline(Ui::IconButton.new(icon: "copy", label: "Copy", loading: true))
    assert_selector "button[disabled][aria-busy=true]"

    render_inline(Ui::IconButton.new(icon: "copy", label: "Copy", disabled: true))
    assert_selector "button[disabled]"
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::IconButtonPreview
  end
end
