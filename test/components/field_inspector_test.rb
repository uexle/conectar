require "test_helper"

class FieldInspectorTest < ViewComponent::TestCase
  test "the table: name, identifier read-only, display field, owner editable on a draft, Save and Delete" do
    preview("table")

    within "section[data-mode=table]" do
      assert_selector "header p", text: "Table"
      assert_no_selector "header code"
      assert_no_selector "header a[aria-label='Close inspector']"
      assert_selector "form#field-inspector-form[action='/loja00000001/models/1'][data-turbo-frame=_top]"
      assert_selector "input#organizations_model_name[value=Orders][aria-required=true]"
      assert_selector "input[name=identifier][disabled][value=orders]"
      assert_selector "select#organizations_model_display_attribute_id option", text: "Default (first text)"
      assert_selector "input[role=switch][name='organizations_model[owned]']:not([disabled])"
      assert_selector "button[type=submit][form=field-inspector-form]", text: "Save"
      assert_selector "button", text: "Delete table"
    end
    # As in a DetailPanel: Discard and Save last on the title line, no foot, Delete in the danger zone at the end.
    assert_no_selector "section[data-mode=table] > footer"
    assert_equal [ "Discard", "Save" ], page.all("#field-inspector-title + div > a, #field-inspector-title + div > button").map { |node| node.text.strip }
    assert_selector "section[data-mode=table] div.overflow-y-auto > div.border-t:last-child button", text: "Delete table"
  end

  test "the bar has the mono kicker on the left; the title is 20/600, 16 and then 20 from the sides" do
    preview("table")

    assert_selector "section[data-mode=table] header > p.font-ui-mono.uppercase:first-child", text: "Table"
    assert_selector "section[data-mode=table] div.px-4.py-5.sm\\:px-5 h2#field-inspector-title.text-ui-page"
  end

  test "an applied enumeration keeps its type and value names, changes colors and appends values" do
    preview("enumeration")

    within "section[data-mode=field][data-selected='12']" do
      assert_selector "header p", text: "Field"
      assert_no_selector "header code"
      assert_selector "header a[aria-label='Close inspector'][href='/loja00000001/models/1'][data-model-builder-target=close]"
      assert_selector "form[action='/loja00000001/models/1/attributes/12'][data-controller=schema-attribute]"
      assert_selector "select#organizations_model_attribute_kind[disabled][data-schema-locked=true]"
      assert_selector "[data-controller=schema-enum] [data-schema-enum-target=row]", count: 3
      assert_selector "input[name='organizations_model_attribute[enum_values][0][value]'][value=Open][readonly]"
      assert_selector "input[type=radio][name='organizations_model_attribute[enum_values][0][color]'][value=warning][checked]:not([disabled])"
      assert_selector "[data-schema-enum-target=row] span.bg-ui-warning"
      assert_no_selector "[data-schema-enum-target=list] button[aria-label='Remove value']"
      assert_selector "button[data-action='schema-enum#add']", text: "Value"
      assert_text "After publishing you can only add values at the end"
      assert_selector "input[role=switch][name='organizations_model_attribute[required]']:not([disabled])"
      assert_selector "a[data-model-builder-target=discard][href='/loja00000001/models/1?field=12']", text: "Discard"
      assert_no_button "Delete field"
    end
  end

  test "a value per kind for the default, only one of them shown by schema-attribute" do
    preview("enumeration")
    assert_selector "[data-default-kinds=text] input[aria-describedby='organizations_model_attribute_default_value-hint']:not([aria-invalid])", visible: :all

    within "[data-schema-attribute-target=defaultValue]" do
      %w[ text integer decimal date boolean enumeration ].each do |kind|
        assert_selector "[data-default-kinds=#{kind}]", visible: :all
      end
      assert_selector "[data-default-kinds=enumeration][data-schema-attribute-target='defaultField defaultEnum'] select option", text: "Paid", visible: :all
    end
  end

  test "a new many-to-many relation: target, cardinality and the auxiliary name, Create and Discard back to the table" do
    preview("new_relation")

    within "section[data-mode=field][data-selected=new]" do
      assert_selector "h2", text: "New field"
      assert_selector "form[action='/loja00000001/models/1/attributes'][method=post]"
      assert_selector "input#organizations_model_attribute_name[autofocus]"
      assert_selector "select#organizations_model_attribute_related_model_id option", text: "Customers"
      assert_selector "select#organizations_model_attribute_cardinality option[selected][value=n_to_n]"
      assert_selector "[data-schema-attribute-target=junction] input#organizations_model_attribute_junction_name"
      assert_selector "[data-schema-attribute-target=unique] input[role=switch]"
      assert_selector "button[form=field-inspector-form]", text: "Create"
      assert_selector "a[href='/loja00000001/models/1']", text: "Discard"
    end
  end

  test "errors stay beside their control; the others are listed on top" do
    preview("error")

    within "section[data-mode=field]" do
      assert_selector "[role=alert]", text: /This could not be saved.*Pick a type that takes a default value/m
      assert_selector "[data-schema-attribute-target=defaultValue] [role=alert]", text: "is invalid"
      assert_selector "[data-default-kinds=text] input[value=soon]", visible: :all
      %w[ text integer decimal date boolean enumeration ].each do |kind|
        assert_selector "[data-default-kinds=#{kind}] [aria-invalid=true][aria-describedby='organizations_model_attribute_default_value-hint organizations_model_attribute_default_value-error']", visible: :all
      end
      assert_selector "p#organizations_model_attribute_default_value-hint", text: /Fills in new records/
      assert_selector "p#organizations_model_attribute_default_value-error[role=alert]", text: "is invalid"
    end
  end

  test "read-only: every control disabled, no Save, no Delete" do
    preview("read_only")

    within "section[data-mode=field]" do
      assert_selector "input#organizations_model_attribute_name[disabled]"
      assert_selector "input[role=switch][disabled]", count: 2
      assert_no_selector "button[form=field-inspector-form]"
      assert_no_selector "button[data-action='schema-enum#add']"
      assert_no_selector "button", text: /Delete/
    end
  end

  test "not found says so, with a way back to the table" do
    preview("missing")

    within "section[data-mode=missing]" do
      assert_selector "h2#field-inspector-title", text: "Not found", visible: :all
      assert_text "This field or key is not in this table anymore."
      assert_selector "a[aria-label='Close inspector'][href='/loja00000001/models/1']"
      assert_no_selector "form"
    end
  end

  test "an enumeration without values starts with one empty row" do
    preview("new_relation")

    assert_selector "[data-schema-enum-target=list] [data-schema-enum-target=row]", count: 1
    assert_equal "", page.find("[data-schema-enum-target=list] input[name='organizations_model_attribute[enum_values][0][value]']").value.to_s
  end

  test "keep values in history: a checkbox off by default for a value field, hidden for a relation, file or many-to-many" do
    preview("enumeration")
    within "section[data-mode=field]" do
      assert_selector "[data-schema-attribute-target=history]:not([hidden]) input[type=checkbox][name='organizations_model_attribute[history_values]']:not([checked])"
      assert_text "Keep values in history"
      kinds = page.find("[data-schema-attribute-target=history]")["data-history-kinds"].split
      assert_equal %w[ boolean date datetime decimal enumeration integer text ], kinds.sort
    end

    preview("new_relation")
    assert_selector "[data-schema-attribute-target=history][hidden]", visible: :all
    assert_no_selector "[data-schema-attribute-target=history]"
  end

  private

  # render_preview keeps the page of the previous render; this one starts afresh.
  def preview(name)
    render_preview(name, from: ModelBuilderPreview)
    @page = nil
  end

  # The assertions in the block look only inside the first element that matches `css`.
  def within(css)
    whole = page
    @page = whole.find(css, visible: :all)
    yield
  ensure
    @page = whole
  end
end
