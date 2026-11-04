# The project diagram: the catalog (orders, their customers with changes to publish, the products through an order items
# junction, the products' suppliers and a table with no relation), one table open with a field, and
# a project with no tables. The records are built in memory, never saved; on the real page they come
# from Tenant::ModelsController.
class SchemaCanvasPreview < ViewComponent::Preview
  def catalog = canvas(models: shop)

  def open_table
    models = shop
    orders = models.find { |model| model.identifier == "orders" }
    canvas(models:, selected: orders, field: 32)
  end

  def empty = canvas(models: [])

  private

  def canvas(models:, selected: nil, field: nil)
    project = Organizations::Project.new(id: 1, name: "Loja", identifier: "loja00000001")
    link_data = selected ? { turbo_frame: "field_inspector", turbo_action: "advance" } : {}
    render_with_template(template: "schema_canvas_preview/default", locals: { canvas: SchemaCanvas.new(models:, project:, selected:, field:, link_data:) })
  end

  def shop
    customers = model(1, "Customers", pending: true, fields: [ [ 11, "Name", "text" ], [ 12, "Tax ID", "text" ], [ 13, "Phone", "text" ] ])
    suppliers = model(2, "Suppliers", fields: [ [ 21, "Name", "text" ] ])
    products = model(4, "Products", fields: [ [ 41, "Name", "text" ], [ 42, "Price", "decimal" ], [ 43, "Supplier", "relation", suppliers ] ])
    orders = model(3, "Orders", fields: [ [ 31, "Customer", "relation", customers ], [ 32, "Status", "enumeration" ], [ 33, "Placed on", "date" ],
                                          [ 34, "Items", "relation", products, "n_to_n" ] ])
    items = model(5, "Order items", junction: true, published: false,
                                    fields: [ [ 51, "Order", "relation", orders ], [ 52, "Product", "relation", products ], [ 53, "Quantity", "integer" ] ])
    notes = model(6, "Notes", published: false, fields: [])
    [ customers, suppliers, orders, products, items, notes ]
  end

  def model(id, name, fields:, junction: false, published: true, pending: false)
    model = saved(Organizations::Model, id:, project_id: 1, name:, identifier: name.parameterize(separator: "_"), junction:,
                  publication_status: published ? "published" : "draft", published_at: (Time.current if published))
    attributes = fields.map do |attribute_id, field_name, kind, related, cardinality|
      saved(Organizations::ModelAttribute, id: attribute_id, model_id: id, name: field_name, identifier: field_name.parameterize(separator: "_"), kind:,
            related_model_id: related&.id, cardinality: (cardinality || "n_to_one" if related), position: attribute_id, applied_at: (Time.current if published))
        .tap { |attribute| loaded(attribute, :related_model, related) }
    end
    loaded(model, :model_attributes, attributes)
    model.define_singleton_method(:unpublished_changes?) { pending }
    model
  end

  # A row as if read from the database: persisted, with every column.
  def saved(klass, **attributes)
    klass.instantiate(klass.column_defaults.merge(attributes.stringify_keys).transform_values { |value| value.is_a?(Array) ? value.to_json : value })
  end

  def loaded(record, name, target)
    association = record.association(name)
    association.target = target
    association.loaded!
    record
  end
end
