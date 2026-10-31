require "test_helper"

class Ui::ButtonTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "renders a button of type button by default" do
    render_inline(Ui::Button.new) { "Save" }

    assert_selector "button[type=button]", text: "Save"
  end

  test "renders type submit" do
    render_inline(Ui::Button.new(type: :submit)) { "Save" }

    assert_selector "button[type=submit]"
  end

  test "renders a link when href is given" do
    render_inline(Ui::Button.new(href: "/projects")) { "Open" }

    assert_selector "a[href='/projects']", text: "Open"
    assert_no_selector "button"
  end

  test "passes extra attributes to the root" do
    render_inline(Ui::Button.new(id: "go", data: { turbo_confirm: "Sure?" }, aria: { describedby: "hint" })) { "Go" }

    assert_selector "button#go[data-turbo-confirm='Sure?'][aria-describedby=hint]"
  end

  test "refuses class and style" do
    assert_raises(ArgumentError) { render_inline(Ui::Button.new(class: "x")) { "Save" } }
    assert_raises(ArgumentError) { render_inline(Ui::Button.new(style: "color: red")) { "Save" } }
  end

  test "refuses a variant outside the list and names the list" do
    error = assert_raises(ArgumentError) { Ui::Button.new(variant: :primary) }

    assert_includes error.message, ":default"
  end

  test "refuses a size or type outside the list" do
    assert_raises(ArgumentError) { Ui::Button.new(size: :xl) }
    assert_raises(ArgumentError) { Ui::Button.new(type: :reset) }
  end

  test "refuses to render without content" do
    assert_raises(ArgumentError) { render_inline(Ui::Button.new) }
  end

  test "loading is disabled, busy and announced to screen readers only" do
    render_inline(Ui::Button.new(loading: true)) { "Save" }

    assert_selector "button[disabled][aria-busy=true]", text: "Save"
    assert_selector "span.sr-only", text: "Loading"
  end

  test "a submit button carries a spinner that shows only while its form is busy" do
    render_inline(Ui::Button.new(type: :submit)) { "Save" }
    assert_selector "button[type=submit]:not([disabled]) span.loading.hidden[aria-hidden=true]", visible: :all

    render_inline(Ui::Button.new) { "Open" }
    assert_no_selector "span.loading", visible: :all

    render_inline(Ui::Button.new(href: "/x")) { "Go" }
    assert_no_selector "span.loading", visible: :all
  end

  test "loading text follows the locale" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::Button.new(loading: true)) { "Salvar" } }

    assert_selector "span.sr-only", text: "Carregando"
  end

  test "disabled button has the disabled attribute" do
    render_inline(Ui::Button.new(disabled: true)) { "Save" }

    assert_selector "button[disabled]"
  end

  test "disabled link drops href and is not tabbable" do
    render_inline(Ui::Button.new(href: "/projects", disabled: true)) { "Open" }

    assert_selector "a[aria-disabled=true][tabindex='-1']"
    assert_no_selector "a[href]"
  end

  test "icon is decorative" do
    render_inline(Ui::Button.new(icon: "plus")) { "New" }

    assert_selector "button svg[aria-hidden=true]"
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::ButtonPreview
  end
end
