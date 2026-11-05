class RecordPagePreview < ViewComponent::Preview
  class Order < RecordPanelPreview::Order
    attribute :notes, :string
    attr_accessor :created_at, :updated_at

    def self.catalog_rules = super + [ { kind: "text", column: "notes", identifier: "notes" } ]
  end

  class OwnedOrder < Order
    Owner = Struct.new(:name)

    def self.reflect_on_association(name) = name.to_s == "owned_by" || super
    def owned_by = Owner.new("Ana Lima")
  end

  class Relations < RecordPanel::Relations
    def tabs = []
  end

  def with_owner = render_page(record: order(OwnedOrder))
  def without_owner = render_page(record: order)
  def read_only = render_page(record: order, can_update: false)
  def new_record = render_page(record: Order.new(status: "open"), mode: :new)

  def validation_error
    record = order
    title = record.title
    record.title = ""
    record.errors.add(:title, :blank)
    render_page(record:, mode: :edit, title:)
  end

  private

  def order(klass = Order)
    klass.new(id: 1042, title: "PED-1042", status: "sent", total: BigDecimal("1240.00"), placed_on: Date.current,
              paid: true, customer: RecordPanelPreview::Customer.new(7, "Loja Aurora"),
              notes: "Confirm the delivery time.\nThe customer asked for gift wrapping.",
              created_at: 2.days.ago, updated_at: 2.hours.ago)
  end

  def render_page(record:, mode: :show, can_update: true, title: nil)
    project = RecordPanelPreview::Project.new("store0000001")
    model = RecordPanelPreview::Model.new(1, "Orders", "orders")
    relations = Relations.new(record, project:, model:, actor: nil)
    render RecordPage.new(record:, mode:, project:, model:, relations:, title:, neighbors: [ 1041, 1043 ], can_update:,
                          can_delete: can_update)
  end
end
