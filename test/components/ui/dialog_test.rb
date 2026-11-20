require "test_helper"

class Ui::DialogTest < ViewComponent::TestCase
  include ComponentTestHelper

  def dialog(**args)
    render_inline(Ui::Dialog.new(title: "Rename", id: "rename", **args)) do |component|
      component.with_trigger(label: "Rename") unless args[:no_trigger]
      "Body"
    end
  end

  test "renders a native dialog named by its title, with a close button" do
    dialog

    assert_selector "dialog#rename-dialog[aria-labelledby='rename-title']", visible: :all
    assert_selector "h2#rename-title", text: "Rename", visible: :all
    assert_selector "dialog button[aria-label=Close][data-action='ui--dialog#close']", visible: :all
    assert_selector "button[aria-haspopup=dialog][data-action='ui--dialog#open']", text: "Rename"
    assert_selector "[data-ui--dialog-dismissible-value=true]"
    assert_selector "dialog[data-action~='keydown->ui--dialog#keydown'][data-action~='cancel->ui--dialog#cancel']", visible: :all
  end

  test "the header is at least 48 px (a long title wraps) with a hairline and the footer 56 px with the actions on the right" do
    render_inline(Ui::Dialog.new(title: "Rename", id: "rename")) do |component|
      component.with_footer { "Actions" }
      "Body"
    end

    assert_selector "dialog > div > div.min-h-12.border-b.border-ui-border.px-4 h2#rename-title", visible: :all
    assert_selector "dialog > div > div.h-14.justify-end.border-t.px-4", text: "Actions", visible: :all
  end

  test "the trigger takes a leading icon next to its label" do
    render_inline(Ui::Dialog.new(title: "Delete", id: "del")) do |component|
      component.with_trigger(label: "Delete", leading_icon: "trash", variant: :danger)
      "Body"
    end

    assert_selector "button[data-action='ui--dialog#open']", text: "Delete"
    assert_selector "button[data-action='ui--dialog#open'] svg"
  end

  test "the command attributes reach the trigger without replacing the dialog action" do
    render_inline(Ui::Dialog.new(title: "New project")) do |component|
      component.with_trigger(label: "New project", icon: "plus", data: { command: "New project" }, aria: { keyshortcuts: "N" })
      "Body"
    end

    assert_selector "button[data-command='New project'][aria-keyshortcuts=N][aria-label='New project']" \
      "[data-action='ui--dialog#open'][data-ui--dialog-target=trigger][aria-haspopup=dialog]"
  end

  test "adds behavior to the native dialog alongside its own actions" do
    data = { controller: "submit-shortcut", action: "keydown->submit-shortcut#submit" }
    render_inline(Ui::Dialog.new(title: "Edit", dialog_data: data)) { "Body" }

    assert_selector "dialog[data-controller=submit-shortcut][data-ui--dialog-target=dialog]" \
      "[data-action~='keydown->ui--dialog#keydown'][data-action~='keydown->submit-shortcut#submit']", visible: :all
  end

  test "dismissible: false has no close button" do
    dialog(dismissible: false)

    assert_no_selector "dialog button[aria-label=Close]", visible: :all
    assert_selector "[data-ui--dialog-dismissible-value=false]"
  end

  test "size sets the width" do
    { sm: 400, md: 520, lg: 640 }.each do |size, width|
      dialog(size:)

      assert_selector "dialog.w-\\[min\\(#{width}px\\,calc\\(100\\%-2rem\\)\\)\\]", visible: :all
    end
  end

  test "open: and the footer slot" do
    render_inline(Ui::Dialog.new(title: "Rename", open: true)) do |component|
      component.with_footer { "Actions" }
      "Body"
    end

    assert_selector "[data-ui--dialog-open-value=true]"
    assert_selector "dialog div.border-t", text: "Actions", visible: :all
  end

  test "refuses what it cannot render" do
    assert_raises(ArgumentError) { Ui::Dialog.new(title: "") }
    assert_raises(ArgumentError) { Ui::Dialog.new(title: "A", size: :huge) }
    assert_raises(ArgumentError) { Ui::Dialog.new(title: "A", class: "x") }
    assert_raises(ArgumentError) { Ui::Dialog.new(title: "A", style: "x") }
    assert_raises(ArgumentError) { render_inline(Ui::Dialog.new(title: "A")) }
  end

  test "an icon trigger is an icon button named by its label" do
    render_inline(Ui::Dialog.new(title: "Menu")) do |component|
      component.with_trigger(label: "Open menu", icon: "list", variant: :ghost)
      "Body"
    end

    assert_selector "button[aria-label='Open menu'][aria-haspopup=dialog][data-action='ui--dialog#open'] svg"
  end

  test "preview scenarios" do
    assert_preview_scenarios Ui::DialogPreview
  end
end
