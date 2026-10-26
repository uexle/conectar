require "test_helper"

class Ui::ChipTest < ViewComponent::TestCase
  include ComponentTestHelper

  test "neutral chip shows the label in a 22 px pill with a hairline" do
    render_inline(Ui::Chip.new) { "Mariana" }

    assert_selector "span.h-\\[22px\\].rounded-full.border-ui-border", text: "Mariana"
    assert_no_selector "a"
    assert_no_selector "button"
  end

  test "size md is the height of a control, with a matching remove" do
    render_inline(Ui::Chip.new(variant: :filter, size: :md, remove: { label: "Remove", href: "/x" })) { "Status: open" }

    assert_selector "span.h-8.px-3.rounded-full", text: "Status: open"
    assert_selector "a.size-6[aria-label=Remove]"
    assert_no_selector ".h-\\[22px\\]"
  end

  test "a tone adds a decorative dot with the tone's color, the same table as Status" do
    Ui::Status::TONES.each do |tone, color|
      render_inline(Ui::Chip.new(tone:)) { "Open" }

      assert_selector "span[aria-hidden=true].size-2[class~='#{color}']"
    end
    render_inline(Ui::Chip.new) { "Open" }
    assert_no_selector "span[aria-hidden=true]"
  end

  test "variants set the fill" do
    render_inline(Ui::Chip.new(variant: :filter)) { "Status is Open" }
    assert_selector "span.bg-ui-accent-soft"

    render_inline(Ui::Chip.new(variant: :brand)) { "New" }
    assert_selector "span.bg-ui-brand.font-medium"
  end

  test "href makes the whole pill a link; disabled takes the href away" do
    render_inline(Ui::Chip.new(href: "/people/1")) { "Mariana" }
    assert_selector "a[href='/people/1'].rounded-full", text: "Mariana"

    render_inline(Ui::Chip.new(href: "/people/1", disabled: true)) { "Mariana" }
    assert_no_selector "a"
    assert_selector "span.text-ui-text-3", text: "Mariana"
  end

  test "remove with data renders a labelled button that carries the data" do
    render_inline(Ui::Chip.new(variant: :filter, remove: { label: "Remove Open", data: { action: "x#y" } })) { "Open" }

    assert_selector "button[type=button][aria-label='Remove Open'][data-action='x#y']"
    assert_selector "button svg"
  end

  test "remove with href renders a labelled link" do
    render_inline(Ui::Chip.new(variant: :filter, remove: { label: "Remove Open", href: "/list" })) { "Open" }

    assert_selector "a[aria-label='Remove Open'][href='/list']"
    assert_no_selector "button"
  end

  test "a link chip that is removable keeps the remove control beside the link, never inside it" do
    render_inline(Ui::Chip.new(href: "/people/1", remove: { label: "Remove", data: {} })) { "Mariana" }

    assert_selector "span > a[href='/people/1']", text: "Mariana"
    assert_selector "span > button[aria-label=Remove]"
    assert_no_selector "a button"
  end

  test "disabled disables the remove button" do
    render_inline(Ui::Chip.new(variant: :filter, disabled: true, remove: { label: "Remove", href: "/x" })) { "Open" }

    assert_selector "button[disabled][aria-label=Remove]"
    assert_no_selector "a"
  end

  test "extra attributes go to the root" do
    render_inline(Ui::Chip.new(data: { value: "7" }, id: "chip")) { "Open" }

    assert_selector "span#chip[data-value='7']"
  end

  test "refuses what does not fit" do
    assert_raises(ArgumentError) { render_inline(Ui::Chip.new) }
    assert_raises(ArgumentError) { Ui::Chip.new(class: "x") }
    assert_raises(ArgumentError) { Ui::Chip.new(style: "x") }
    assert_raises(ArgumentError) { Ui::Chip.new(variant: :big) }
    assert_raises(ArgumentError) { Ui::Chip.new(tone: :pink) }
    assert_raises(ArgumentError) { Ui::Chip.new(variant: :filter, tone: :success) }
    assert_raises(ArgumentError) { Ui::Chip.new(variant: :filter, href: "/x") }
    assert_raises(ArgumentError) { Ui::Chip.new(remove: { href: "/x" }) }
    assert_raises(ArgumentError) { Ui::Chip.new(remove: { label: "x", other: 1 }) }
    assert_raises(ArgumentError) { Ui::Chip.new(variant: :brand, remove: { label: "x" }) }
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::ChipPreview
  end
end
