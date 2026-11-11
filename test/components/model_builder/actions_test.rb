require "test_helper"

class ModelBuilder::ActionsTest < ViewComponent::TestCase
  PROJECT = Organizations::Project.new(identifier: "loja00000001")
  MODEL = Organizations::Model.new(id: 1, name: "Orders", identifier: "orders", published_at: Time.current, publication_status: "published")

  test "on the builder: only the switch to the records, Structure current" do
    render_inline(ModelBuilder::Actions.new(model: MODEL, project: PROJECT, current: :structure, data_path: "/loja00000001/orders"))

    assert_selector "nav[aria-label='Data or structure'] a[href='/loja00000001/orders']", text: "Data"
    assert_selector "nav a[aria-current=page][href='/loja00000001/models/1']", text: "Structure"
    # Beside the switch, the narrow screen's single button goes to the other view.
    assert_selector "a[href='/loja00000001/orders']", text: "Data", count: 2
    assert_selector "a[href='/loja00000001/models/1']", text: "Structure", count: 1
    assert_no_selector "#model-builder-status"
    assert_no_selector "#model-builder-publish"
  end

  test "on the records: the switch with Data current" do
    render_inline(ModelBuilder::Actions.new(model: MODEL, project: PROJECT, current: :data, data_path: "/loja00000001/orders"))

    assert_selector "nav a[aria-current=page][href='/loja00000001/orders']", text: "Data"
    assert_selector "a[href='/loja00000001/models/1']", text: "Structure", count: 2
    assert_selector "a[href='/loja00000001/orders']", text: "Data", count: 1
  end

  test "without the records' path it renders nothing" do
    render_inline(ModelBuilder::Actions.new(model: MODEL, project: PROJECT, current: :structure))

    assert_equal "", rendered_content
  end
end
