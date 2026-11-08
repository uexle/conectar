require "test_helper"

class Ui::DrawerTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "is the dialog markup docked to the right at 480 px" do
    render_inline(Ui::Drawer.new(title: "Order", id: "order")) do |component|
      component.with_trigger(label: "Open")
      "Body"
    end

    assert_selector "dialog#order-dialog[aria-labelledby='order-title'].ml-auto.h-dvh.sm\\:w-\\[480px\\]", visible: :all
    assert_selector "dialog button[aria-label=Close]", visible: :all
    assert_selector "button[data-action='ui--dialog#open']", text: "Open"
    assert_selector "[data-controller=ui--dialog]"
  end

  test "inherits the 48 px header and the 56 px footer of the dialog" do
    render_inline(Ui::Drawer.new(title: "Order", id: "order")) do |component|
      component.with_footer { "Actions" }
      "Body"
    end

    assert_selector "dialog > div > div.min-h-12.border-b", visible: :all
    assert_selector "dialog > div > div.h-14.justify-end.border-t", text: "Actions", visible: :all
  end

  test "docks to the left with side: left" do
    render_inline(Ui::Drawer.new(title: "Menu", side: :left, id: "nav")) { "Body" }

    assert_selector "dialog#nav-dialog.mr-auto.-translate-x-full.rounded-r-ui-xl", visible: :all
    assert_no_selector "dialog.ml-auto", visible: :all
    assert_raises(ArgumentError) { Ui::Drawer.new(title: "A", side: :top) }
  end

  test "has no size and refuses the same things as the dialog" do
    assert_raises(ArgumentError) { Ui::Drawer.new(title: "A", size: :sm) }
    assert_raises(ArgumentError) { Ui::Drawer.new(title: "") }
    assert_raises(ArgumentError) { Ui::Drawer.new(title: "A", class: "x") }
    assert_raises(ArgumentError) { render_inline(Ui::Drawer.new(title: "A")) }
  end

  test "preview scenarios" do
    assert_preview_scenarios Ui::DrawerPreview
  end
end
