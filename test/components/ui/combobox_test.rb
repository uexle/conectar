require "test_helper"

class Ui::ComboboxTest < ViewComponent::TestCase
  include ComponentTestHelper

  PEOPLE = [ [ "Ana", 1 ], [ "Bruno", 2 ], [ "Carla", 3 ] ].freeze
  Task = Struct.new(:owner_id, :member_ids, keyword_init: true)

  def builder(object = Task.new) = ActionView::Helpers::FormBuilder.new(:task, object, ActionView::Base.empty, {})
  def hidden = page.all("input[type=hidden]", visible: :all)

  test "the visible input is the combobox: id, role, aria, no name" do
    render_inline(Ui::Combobox.new(name: "task[owner_id]", options: PEOPLE, placeholder: "Search", aria: { label: "Owner" }))

    assert_selector "input#task_owner_id[type=text][role=combobox][aria-autocomplete=list][aria-expanded=false]" \
                    "[aria-controls=task_owner_id-listbox][placeholder=Search][aria-label=Owner]"
    assert_no_selector "input[type=text][name]"
    assert_selector "ul#task_owner_id-listbox[role=listbox]", visible: :all
  end

  test "single mode: the chosen value travels hidden under the name and the label shows" do
    render_inline(Ui::Combobox.new(name: "task[owner_id]", options: PEOPLE, selected: [ [ "Bruno", 2 ] ]))

    assert_equal [ [ "task[owner_id]", "2" ] ], hidden.map { |input| [ input[:name], input[:value] ] }
    assert_selector "input[type=text][value=Bruno]"
    assert_no_selector "[aria-multiselectable]", visible: :all
  end

  test "single mode without a choice submits an empty value" do
    render_inline(Ui::Combobox.new(name: "owner", options: PEOPLE))

    assert_equal [ [ "owner", "" ] ], hidden.map { |input| [ input[:name], input[:value] ] }
  end

  test "with a form the name and id come from the builder" do
    render_inline(Ui::Combobox.new(form: builder, attribute: :owner_id, options: PEOPLE))

    assert_selector "input#task_owner_id[role=combobox]"
    assert_equal "task[owner_id]", hidden.first[:name]
  end

  test "multiple mode: name[], a leading empty value, one hidden value and one chip per choice" do
    render_inline(Ui::Combobox.new(form: builder, attribute: :member_ids, options: PEOPLE, multiple: true, selected: [ [ "Ana", 1 ], [ "Carla", 3 ] ]))

    assert_equal [ [ "task[member_ids][]", "" ], [ "task[member_ids][]", "1" ], [ "task[member_ids][]", "3" ] ], hidden.map { |input| [ input[:name], input[:value] ] }
    assert_selector "span[data-ui--combobox-target=chip][data-value='1']", text: "Ana"
    assert_selector "span[data-ui--combobox-target=chip][data-value='3'] button[aria-label='Remove Carla']" \
                    "[data-action='click->ui--combobox#remove'][data-ui--combobox-value-param='3']"
    assert_selector "ul[aria-multiselectable=true]", visible: :all
  end

  test "multiple mode without a form appends [] to the name once" do
    render_inline(Ui::Combobox.new(name: "ids", options: PEOPLE, multiple: true))
    assert_equal "ids[]", hidden.first[:name]

    render_inline(Ui::Combobox.new(name: "ids[]", options: PEOPLE, multiple: true))
    assert_equal "ids[]", hidden.first[:name]
  end

  test "options are listed as options, minus the chosen ones when multiple" do
    render_inline(Ui::Combobox.new(name: "owner", options: PEOPLE, selected: [ [ "Ana", 1 ] ]))
    assert_selector "li[role=option]", count: 3, visible: :all
    assert_selector "li[role=option][data-value='1'][aria-selected=true]", text: "Ana", visible: :all

    render_inline(Ui::Combobox.new(name: "ids", options: PEOPLE, multiple: true, selected: [ [ "Ana", 1 ] ]))
    assert_selector "li[role=option]", count: 2, visible: :all
    assert_no_selector "li[role=option][data-value='1']", visible: :all
  end

  test "src goes to the controller; the list starts empty" do
    render_inline(Ui::Combobox.new(name: "owner", src: "/people/search"))

    assert_selector "[data-controller=ui--combobox][data-ui--combobox-src-value='/people/search']"
    assert_no_selector "li[role=option]", visible: :all
  end

  test "the controller gets the initial state, the open flag and the texts from i18n" do
    I18n.with_locale(:"pt-BR") { render_inline(Ui::Combobox.new(name: "owner", src: "/x", multiple: true, state: :loading, open: true)) }

    root = page.find("[data-controller=ui--combobox]", visible: :all)
    assert_equal "loading", root["data-ui--combobox-state-value"]
    assert_equal "true", root["data-ui--combobox-open-value"]
    assert_equal "true", root["data-ui--combobox-multiple-value"]
    assert_equal "Nenhum resultado", root["data-ui--combobox-empty-value"]
    assert_equal "Buscando…", root["data-ui--combobox-loading-value"]
    assert_equal "Não foi possível carregar os resultados", root["data-ui--combobox-error-value"]
    assert_equal "Remover %{name}", root["data-ui--combobox-remove-value"]
    assert_equal "%{count} resultado", root["data-ui--combobox-count-one-value"]
    assert_equal "%{count} resultados", root["data-ui--combobox-count-other-value"]
  end

  test "closed by default" do
    render_inline(Ui::Combobox.new(name: "owner", src: "/x"))

    assert_no_selector "[data-ui--combobox-open-value]", visible: :all
    assert_equal "idle", page.find("[data-controller=ui--combobox]", visible: :all)["data-ui--combobox-state-value"]
  end

  test "a chip template is there for the controller to clone, with the icons rendered" do
    render_inline(Ui::Combobox.new(name: "ids", options: PEOPLE, multiple: true))

    assert_selector "template[data-ui--combobox-target=chipTemplate]", visible: :all
    assert_includes page.native.to_html, "<svg"
  end

  test "disabled disables inputs and hides chip removal" do
    render_inline(Ui::Combobox.new(name: "ids", options: PEOPLE, multiple: true, selected: [ [ "Ana", 1 ] ], disabled: true))

    assert_selector "input[type=text][disabled]"
    assert_no_selector "span[data-ui--combobox-target=chip] button"
    assert_no_selector "[data-ui--combobox-target=caret]", visible: true
    assert hidden.all? { |input| input[:disabled] }
  end

  test "aria-invalid goes to the input and the box turns danger by it" do
    render_inline(Ui::Combobox.new(name: "owner", options: PEOPLE, aria: { invalid: true }))

    assert_selector "input[role=combobox][aria-invalid=true]"
    assert_selector "div.has-aria-invalid\\:border-ui-danger"
  end

  test "the list is named by the Field label unless the caller gives a name" do
    render_inline(Ui::Combobox.new(name: "owner", options: PEOPLE))
    assert_selector "ul[aria-labelledby=owner-label]", visible: :all

    render_inline(Ui::Combobox.new(name: "owner", options: PEOPLE, aria: { label: "Owner" }))
    assert_selector "ul[aria-label=Owner]", visible: :all
  end

  test "Option renders the value, the escaped label and the check" do
    render_inline(Ui::Combobox::Option.new(value: 7, label: "<b>Ana</b>"))

    assert_selector "li[role=option][data-value='7'][aria-selected=false]"
    assert_no_selector "b"
    assert_text "<b>Ana</b>"
    assert_selector "li svg"
  end

  test "Option takes an id and a selected mark" do
    render_inline(Ui::Combobox::Option.new(value: "a", label: "A", id: "opt-1", selected: true))

    assert_selector "li#opt-1[aria-selected=true]"
  end

  test "refuses what does not fit" do
    assert_raises(ArgumentError) { Ui::Combobox.new(options: PEOPLE) }
    assert_raises(ArgumentError) { Ui::Combobox.new(name: "x") }
    assert_raises(ArgumentError) { Ui::Combobox.new(name: "x", src: "/x", options: PEOPLE) }
    assert_raises(ArgumentError) { Ui::Combobox.new(name: "x", options: PEOPLE, size: :xl) }
    assert_raises(ArgumentError) { Ui::Combobox.new(name: "x", options: PEOPLE, state: :busy) }
    assert_raises(ArgumentError) { Ui::Combobox.new(name: "x", options: PEOPLE, selected: [ [ "A", 1 ], [ "B", 2 ] ]) }
    assert_raises(ArgumentError) { Ui::Combobox.new(name: "x", options: [ "Ana" ]) }
    assert_raises(ArgumentError) { Ui::Combobox.new(name: "x", options: PEOPLE, class: "x") }
    assert_raises(ArgumentError) { Ui::Combobox.new(name: "x", options: PEOPLE, style: "x") }
    assert_raises(ArgumentError) { Ui::Combobox::Option.new(value: 1, label: "") }
    assert_raises(ArgumentError) { Ui::Combobox::Option.new(value: 1, label: "A", class: "x") }
  end

  test "en and pt-BR have the same combobox keys" do
    keys = ->(locale) { I18n.t("ui.combobox", locale:).then { |tree| tree.transform_values { |v| v.is_a?(Hash) ? v.keys.sort : v.class } } }

    assert_equal keys.call(:en), keys.call(:"pt-BR")
    assert_equal %i[count empty error loading remove], keys.call(:en).keys.sort
  end

  test "preview has the six scenarios" do
    assert_preview_scenarios Ui::ComboboxPreview
  end
end
