# The record panel as it opens beside the grid: reading a record, editing it, a form that came back
# with an error, a new record and a record that is not there. The order is a fake with the catalog
# of a published model; on the real page it is the model's record (Tenant::RecordsController).
class RecordPanelPreview < ViewComponent::Preview
  def show = panel(mode: :show)

  def edit = panel(mode: :edit)

  def error
    record = order
    record.title = ""
    record.errors.add(:title, :blank)
    panel(mode: :edit, record:)
  end

  def new_record = panel(mode: :new, record: Order.new(status: "open"))

  def missing = panel(mode: :missing, record: nil)

  def dark = panel(mode: :show, dark: true)

  Project = Struct.new(:identifier) do
    def to_param = identifier
  end
  Model = Struct.new(:id, :name, :identifier)
  Customer = Struct.new(:id, :display_label)
  Attachment = Struct.new(:filename) do
    def attached? = filename.present?
  end

  # A record of a published "Orders" model: what Organizations::Model::Entry answers to the panel.
  class Order
    include ActiveModel::Model
    include ActiveModel::Attributes

    RULES = [
      { kind: "text", column: "title", identifier: "title", required: true },
      { kind: "enumeration", column: "status", identifier: "status", enum_values: %w[ open sent paid ],
        enum_colors: { "open" => "warning", "sent" => "info", "paid" => "success" } },
      { kind: "decimal", column: "total", identifier: "total" },
      { kind: "date", column: "placed_on", identifier: "placed_on" },
      { kind: "boolean", column: "paid", identifier: "paid" },
      { kind: "relation", column: "customer_id", identifier: "customer" },
      { kind: "file", column: "invoice", identifier: "invoice" }
    ].freeze
    FIELDS = %w[ title status total placed_on paid customer_id invoice ].freeze

    attribute :id, :integer
    attribute :title, :string
    attribute :status, :string
    attribute :total, :decimal
    attribute :placed_on, :date
    attribute :paid, :boolean
    attr_accessor :customer

    def self.model_name = ActiveModel::Name.new(self, nil, "Record")
    def self.catalog_rules = RULES
    def self.catalog_rule_for(name) = RULES.find { |rule| rule[:column] == name.to_s || rule[:identifier] == name.to_s }
    def self.link_rules = []
    def self.reflect_on_association(name) = name.to_s == "customer"
    def self.show_attribute_names = [ "id", *FIELDS ]
    def self.editable_attribute_names = FIELDS
    def self.created_with_attribute_names = FIELDS

    def persisted? = id.present?
    def display_label = title.presence || "Order #{id}"
    def customer_id = customer&.id
    def invoice = Attachment.new(nil)
  end

  # The tab of a relation that points here; its list loads only when that tab is shown.
  RELATIONS = [ { key: "deliveries", title: "Deliveries", list: -> { { title: "Deliveries", url: "#", items: [], target: nil } } } ].freeze

  private

  def order
    Order.new(id: 1042, title: "Mariana Souza", status: "sent", total: BigDecimal("1240.00"), placed_on: Date.new(2026, 10, 18),
              paid: true, customer: Customer.new(7, "Loja Aurora"))
  end

  def panel(mode:, record: order, dark: false)
    panel = RecordPanel.new(
      record:, mode:, model: Model.new(1, "Order", "orders"), project: Project.new("store0000001"),
      url: ->(**changes) { "/store/orders?#{changes.compact.to_query}" }, choices_url: ->(*) { "/store/orders/relation_choices" },
      relations: RELATIONS, can_update: true, can_delete: true
    )
    render_with_template(template: "record_panel_preview/default", locals: { panel:, dark: })
  end
end
