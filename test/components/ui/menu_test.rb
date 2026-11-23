require "test_helper"

class Ui::MenuTest < ViewComponent::TestCase
  include ComponentTestHelper

  def menu(**args)
    render_inline(Ui::Menu.new(label: "Actions", id: "actions", **args)) do |component|
      component.with_trigger(label: "Actions")
      yield component
      nil
    end
  end

  test "is a role=menu panel opened by a menu button" do
    menu { |m| m.with_item(label: "Edit", href: "/edit") }

    assert_selector "button[popovertarget='actions-panel'][aria-haspopup=menu]"
    assert_selector "div#actions-panel[popover=auto][role=menu][aria-label=Actions]"
    assert_selector "[data-controller='ui--popover ui--menu']"
  end

  test "an item with href is a link and one without is a button carrying its data" do
    menu do |m|
      m.with_item(label: "Edit", href: "/edit", icon: "pencil-simple", shortcut: "E")
      m.with_item(label: "Duplicate", data: { action: "x#y" })
    end

    assert_selector "a[role=menuitem][href='/edit'][tabindex='-1']", text: "Edit"
    assert_selector "a[role=menuitem] svg[aria-hidden=true]"
    assert_selector "a[role=menuitem] kbd", text: "E"
    assert_selector "button[type=button][role=menuitem][data-action='x#y']", text: "Duplicate"
    # tabindex -1 items lose any outline to a global rule unless the ring is important.
    assert_selector "[role=menuitem].focus-visible\\:outline-2\\!.focus-visible\\:outline-ui-accent\\!"
  end

  test "detail sits after the label in caption, and a blank one renders nothing" do
    menu do |m|
      m.with_item(label: "Model: Orders", href: "/orders", detail: "Store")
      m.with_item(label: "Model: Clients", href: "/clients", detail: "")
    end

    assert_selector "a[role=menuitem][href='/orders'] [data-menu-detail].text-ui-caption.text-ui-text-3", text: "Store"
    assert_no_selector "a[href='/clients'] [data-menu-detail]"
  end

  test "danger tones the text and disabled takes the href away" do
    menu do |m|
      m.with_item(label: "Delete", tone: :danger)
      m.with_item(label: "Edit", href: "/edit", disabled: true)
    end

    assert_selector "button[role=menuitem].text-ui-danger", text: "Delete"
    assert_selector "a[role=menuitem][aria-disabled=true]:not([href])", text: "Edit"
  end

  test "current marks the item and a method makes it a form" do
    menu do |m|
      m.with_item(label: "Aurora", href: "/aurora", current: true)
      m.with_item(label: "Log out", href: "/logout", method: :delete)
    end

    assert_selector "a[role=menuitem][aria-current=true][href='/aurora']", text: "Aurora"
    assert_selector "a[aria-current=true] svg[aria-hidden=true]"
    assert_no_selector "button[role=menuitem] svg", visible: :all
    assert_selector "form[action='/logout'] input[name=_method][value=delete]", visible: :all
    assert_selector "form[action='/logout'] button[role=menuitem]", text: "Log out", visible: :all
  end

  test "the panel is 12rem wide at least, or as wide as the trigger with match_width" do
    menu { |m| m.with_item(label: "Edit", href: "/edit") }
    assert_selector "[role=menu].min-w-48", visible: :all

    menu(match_width: true) { |m| m.with_item(label: "Edit", href: "/edit") }
    assert_no_selector "[role=menu].min-w-48", visible: :all
    assert_selector "[role=menu].min-w-\\[max\\(anchor-size\\(width\\)\\,12rem\\)\\]", visible: :all
  end

  test "a separator has its role" do
    menu do |m|
      m.with_item(label: "Edit", href: "/edit")
      m.with_separator
      m.with_item(label: "Delete")
    end

    assert_selector "div[role=separator]"
  end

  test "open: opens it at load without focusing an item" do
    menu(open: true) { |m| m.with_item(label: "Edit", href: "/edit") }

    assert_selector "div[popover=manual][role=menu]"
    assert_selector "[data-ui--menu-open-value=true]"
  end

  test "refuses what it cannot render" do
    assert_raises(ArgumentError) { Ui::Menu.new(label: "") }
    assert_raises(ArgumentError) { Ui::Menu::Item.new(label: "") }
    assert_raises(ArgumentError) { Ui::Menu::Item.new(label: "A", tone: :loud) }
    assert_raises(ArgumentError) { Ui::Menu::Item.new(label: "A", class: "x") }
    assert_raises(ArgumentError) { Ui::Menu.new(label: "A", class: "x") }
    assert_raises(ArgumentError) { menu { |_| } }
    assert_raises(ArgumentError) { render_inline(Ui::Menu.new(label: "A")) { |m| m.with_item(label: "A") } }
  end

  test "preview scenarios" do
    assert_preview_scenarios Ui::MenuPreview
  end
end
