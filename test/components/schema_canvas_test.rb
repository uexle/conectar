require "test_helper"

class SchemaCanvasTest < ViewComponent::TestCase
  test "a card per table with its fields, a line per relation and the junction dashed" do
    preview("catalog")

    assert_selector "section#schema-canvas[aria-label='Project diagram'][data-controller=schema-canvas][data-schema-canvas-key-value='/loja00000001/models']"
    assert_selector "ul[aria-label=Tables] > li[data-schema-canvas-target=card]", count: 6
    assert_selector "li[data-id='3']", text: /Orders.*Customer\s*→ Customers.*Status\s*Enumeration.*Items\s*N:N Products/m
    assert_selector "li[data-id='5'].border-dashed", text: /Order items\s*N:N.*Order\s*→ Orders.*Product\s*→ Products/m
    assert_selector "li[data-id='6']", text: /Notes\s*Draft.*No fields yet/m
    assert_selector "li[data-id='1'] > div span.bg-ui-warning[title='Unpublished changes'] + span.sr-only + a"
    assert_selector "li[data-id='1'] > div > span:first-child.bg-ui-warning"
    assert_no_selector "li[data-id='3'] > div span.bg-ui-warning"
    assert_selector "li[data-id='3'] a[href='/loja00000001/models/3']:not([data-turbo-frame])", text: "Orders"
    assert_no_selector "li[aria-current]"
    assert_selector "svg[aria-hidden=true] g[data-schema-canvas-target=edge]", count: 4
    { "3" => [ "0", "1" ], "5" => [ "0", "3" ], "5 1" => [ "1", "4" ], "4" => [ "2", "2" ] }.each do |from, (row, to)|
      assert_selector "g[data-from='#{from.split.first}'][data-row='#{row}'][data-to='#{to}'] path"
    end
    assert_selector "button", text: "Organize"
    assert_selector "button[aria-label='Zoom in']"
    assert_selector "button[aria-label='Zoom out']"
    assert_selector "output[data-schema-canvas-target=zoom]", text: "100%"
  end

  test "a junction with changes to publish shows the dot before its name and the junction badge" do
    models = SchemaCanvasPreview.new.send(:shop)
    models.find { |model| model.id == 5 }.tap { |junction| junction.published_at = Time.current; junction.define_singleton_method(:unpublished_changes?) { true } }
    render_inline(SchemaCanvas.new(models:, project: Organizations::Project.new(identifier: "loja00000001")))

    assert_selector "li[data-id='5'] > div > span.bg-ui-warning[title='Unpublished changes'] + span.sr-only + a + span", text: "N:N"
    assert_selector "li[data-id='5'] > div span.ml-auto", text: "N:N"
  end

  test "a table goes right of the tables it points to; the ones with no relation after them" do
    canvas = SchemaCanvas.new(models: SchemaCanvasPreview.new.send(:shop), project: nil)
    x = canvas.cards.to_h { |card| [ card.model.name, card.x ] }

    assert_equal x["Customers"], x["Suppliers"]
    assert_operator x["Orders"], :>, x["Customers"]
    assert_equal x["Orders"], x["Products"]
    assert_operator x["Order items"], :>, x["Orders"]
    assert_operator x["Notes"], :>, x["Order items"]
    assert_equal canvas.cards.map { |card| [ card.x, card.y ] }, SchemaCanvas.new(models: SchemaCanvasPreview.new.send(:shop).reverse, project: nil).cards.map { |card| [ card.x, card.y ] }
    orders_to_customers = canvas.edges.find { |edge| edge.from == 3 && edge.to == 1 }
    assert_equal "M336 124 H296 V90 H256", canvas.path(orders_to_customers)
    assert_equal [ 256, 90 ], canvas.end_point(orders_to_customers)
  end

  test "the first paint already has each card in its place, without an inline style" do
    preview("catalog")
    canvas = SchemaCanvas.new(models: SchemaCanvasPreview.new.send(:shop), project: nil)
    css = page.find("style", visible: :all).native.text

    assert_includes css, "#schema-canvas-world{width:#{canvas.width}px;height:#{canvas.height}px}"
    canvas.cards.each do |card|
      assert_selector "li#schema-card-#{card.model.id}"
      assert_includes css, "#schema-card-#{card.model.id}{left:#{card.x}px;top:#{card.y}px}"
    end
    assert_no_selector "[style]"
  end

  test "a relation to itself loops on the card" do
    model = Organizations::Model.new(id: 1, name: "People")
    attribute = Organizations::ModelAttribute.new(id: 1, name: "Manager", kind: "relation", cardinality: "n_to_one", related_model_id: 1)
    model.association(:model_attributes).tap { |association| association.target = [ attribute ] }.loaded!
    attribute.define_singleton_method(:persisted?) { true }
    canvas = SchemaCanvas.new(models: [ model ], project: nil)

    assert_equal "M256 124 H276 V90 H256", canvas.path(canvas.edges.sole)
  end

  test "the open table is marked and its fields open in the inspector" do
    preview("open_table")

    assert_selector "section[data-schema-canvas-selected-value='3']"
    assert_selector "li[aria-current=page][data-id='3'].ring-2"
    assert_selector "li[data-id='3'] a[href='/loja00000001/models/3'][data-turbo-frame=field_inspector]", text: "Orders"
    assert_selector "li[data-id='3'] a[aria-current=page][href='/loja00000001/models/3?field=32'][data-model-builder-target=link]", text: /Status/
    assert_selector "li[data-id='3'] a[href='/loja00000001/models/3?field=31'][data-turbo-action=advance]", text: /Customer/
    assert_selector "li[data-id='1'] a[href='/loja00000001/models/1']:not([data-turbo-frame])"
  end

  test "a project with no tables says so" do
    preview("empty")

    assert_text "No tables yet"
    assert_no_selector "[data-schema-canvas-target=world]"
  end

  private

  def preview(name)
    render_preview(name, from: SchemaCanvasPreview)
    @page = nil
  end
end
