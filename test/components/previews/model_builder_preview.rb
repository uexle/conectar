# The model builder: the table in the inspector, an applied enumeration with a field still pending,
# a new many-to-many relation, a field back with an error, someone who can only read the schema,
# a publication refused, one under way and one that failed, a field that is not there, and the dark theme. The records are built in memory, never saved; on
# the real page they come from Tenant::ModelsController.
class ModelBuilderPreview < ViewComponent::Preview
  def table = builder(inspector: { mode: :table })

  def enumeration
    model = orders(published: true)
    builder(model:, inspector: { mode: :field, attribute: model.model_attributes.second })
  end

  def new_relation
    model = orders
    attribute = Organizations::ModelAttribute.new(model_id: model.id, kind: "relation", cardinality: "n_to_n")
    builder(model:, inspector: { mode: :field, attribute: })
  end

  def error
    model = orders(published: true)
    attribute = model.model_attributes.third
    attribute.default_value = "soon"
    attribute.errors.add(:default_value, :invalid)
    attribute.errors.add(:base, "Pick a type that takes a default value.")
    builder(model:, inspector: { mode: :field, attribute: })
  end

  def read_only
    model = orders(published: true)
    builder(model:, inspector: { mode: :field, attribute: model.model_attributes.first }, can_update: false, can_delete: false)
  end

  def refused
    model = orders
    model.errors.add(:base, "Add a field before publishing.")
    builder(model:, inspector: { mode: :table })
  end

  def publishing
    model = orders(published: true)
    model.publication_status = "publishing"
    builder(model:, inspector: { mode: :table })
  end

  def failed
    model = orders(published: true)
    model.publication_status = "error"
    model.publication_error = "UNIQUE constraint failed: orders.code"
    builder(model:, inspector: { mode: :table })
  end

  def missing = builder(inspector: { mode: :missing })

  def empty = builder(model: orders(fields: false), inspector: { mode: :table })

  def dark = builder(inspector: { mode: :table }, dark: true)

  private

  def builder(inspector:, model: orders, can_update: true, can_delete: true, dark: false)
    project = Organizations::Project.new(id: 1, name: "Loja", identifier: "loja00000001")
    builder = ModelBuilder.new(model:, project:, inspector:, related_models: [ customers ], models: [ model, customers ], can_update:, can_delete:)
    render_with_template(template: "model_builder_preview/default", locals: { builder:, dark: })
  end

  def customers = @customers ||= saved(Organizations::Model, id: 2, project_id: 1, name: "Customers", identifier: "customers", publication_status: "published")

  def orders(published: false, fields: true)
    model = saved(Organizations::Model, id: 1, project_id: 1, name: "Orders", identifier: "orders", owned: true,
                  publication_status: published ? "published" : "draft", published_at: (Time.current if published))
    applied = { applied_at: (Time.current if published) }
    attributes = fields ? [
      saved(Organizations::ModelAttribute, id: 11, model_id: 1, name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one",
            related_model_id: 2, position: 1, **applied).tap { |attribute| loaded(attribute, :related_model, customers) },
      saved(Organizations::ModelAttribute, id: 12, model_id: 1, name: "Status", identifier: "status", kind: "enumeration", required: true, position: 2,
            enum_values: [ { "value" => "Open", "color" => "warning" }, { "value" => "Paid", "color" => "info" }, { "value" => "Delivered", "color" => "success" } ], **applied),
      saved(Organizations::ModelAttribute, id: 13, model_id: 1, name: "Placed on", identifier: "placed_on", kind: "date", position: 3, **applied),
      saved(Organizations::ModelAttribute, id: 14, model_id: 1, name: "Notes", identifier: "notes", kind: "text", position: 4)
    ] : []
    attributes.each { |attribute| loaded(attribute, :unique_key_members, []) }
    loaded(model, :model_attributes, attributes)
    loaded(model, :unique_keys, [])
    loaded(model, :junction_links, [])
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
