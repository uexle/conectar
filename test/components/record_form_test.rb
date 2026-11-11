require "test_helper"

class RecordFormTest < ViewComponent::TestCase
  Order = RecordPanelPreview::Order

  test "the fields come in groups with the control of their kind" do
    render_form(Order.new(status: "open", customer: RecordPanelPreview::Customer.new(7, "Loja Aurora")))

    assert_selector "fieldset legend", text: "Fields"
    assert_selector "fieldset legend", text: "Files"
    assert_no_selector "fieldset legend", text: "Relations"
    assert_selector "label[for=record_title]", text: "Title"
    assert_selector "input[type=text][name='record[title]'][aria-required=true]"
    assert_selector "label[for=record_title] span[aria-hidden=true]", text: "*"
    assert_selector "select[name='record[status]'] option[selected][value=open]"
    assert_selector "input[type=hidden][name='record[total]']", visible: :all
    assert_selector "input[type=hidden][name='record[placed_on]']", visible: :all
    assert_selector "input[type=checkbox][name='record[paid]']"
    assert_selector "label:has(input#record_paid) > span.order-first", text: "Paid"
    assert_selector "input[role=combobox]#record_customer_id[value='Loja Aurora']"
    assert_selector "[data-ui--combobox-src-value='/store0000001/orders/relation_choices?attribute=customer&mode=pick']"
    assert_selector "input[type=hidden][name='record[customer_id]'][value='7']", visible: :all
    assert_selector "input[type=file][name='record[invoice]']", visible: :all
  end

  test "an error sits beside its field and the first field can take the focus" do
    record = Order.new(title: "")
    record.errors.add(:title, :blank)
    record.errors.add(:base, "The record changed meanwhile")
    render_form(record, autofocus: true)

    assert_selector "[role=alert]", text: "The record changed meanwhile"
    assert_selector "input[name='record[title]'][aria-invalid=true][aria-describedby=record_title-error][autofocus]"
    assert_selector "p#record_title-error", text: "can't be blank"
    assert_selector "[autofocus]", count: 1
  end

  test "on the record's own page Fields and Files go in two columns" do
    render_form(Order.new, columns: 2)
    assert_selector "fieldset.lg\\:grid-cols-2", count: 2

    render_form(Order.new)
    assert_no_selector "fieldset.lg\\:grid-cols-2"
  end

  private

  def render_form(record, autofocus: false, columns: 1)
    relations = RecordPanel::Relations.new(record, project: RecordPanelPreview::Project.new("store0000001"),
      model: RecordPanelPreview::Model.new(1, "Order", "orders"), actor: nil)
    render_in_view_context do
      form_with(model: record, url: "/orders") do |form|
        render RecordForm.new(form:, record:, relations:, autofocus:, columns:)
      end
    end
  end
end
