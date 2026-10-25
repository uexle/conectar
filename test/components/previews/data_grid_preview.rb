# The records grid with a cell of every type, sorted by a column, in the dark theme, and editable in
# place (double click or Enter on a cell). The rows
# are fakes; on the real page they come from the model's records (DataGrid::Column.for_entry).
class DataGridPreview < ViewComponent::Preview
  def default = render_with_template(template: "data_grid_preview/default", locals: grid_locals)

  def sorted_descending = render_with_template(template: "data_grid_preview/default", locals: grid_locals(sort: "total", dir: "desc"))

  def dark = render_with_template(template: "data_grid_preview/default", locals: grid_locals.merge(dark: true))

  def editable = render_with_template(template: "data_grid_preview/default", locals: grid_locals(update_url: ->(_) { "#" }, edit_url: ->(_) { "#" }))

  Customer = Struct.new(:display_label)
  Owner = Struct.new(:name)
  Attachment = Struct.new(:filename) do
    def attached? = true
  end
  Order = Struct.new(:id, :status, :placed_on, :total, :items, :paid, :invoice, :customer, :owned_by) do
    def self.reflect_on_association(_name) = true
    def association(name) = Struct.new(:reader).new(public_send(name))
  end

  COLUMNS = [
    DataGrid::Column.new(key: "id", label: "ID", icon: "hash", cell: "Cell::Id", sortable: true),
    DataGrid::Column.new(key: "customer_id", label: "Customer", icon: "arrow-up-right", cell: "Cell::Relation", sortable: true,
                         rule: { kind: "relation", column: "customer_id", identifier: "customer" }, editable: true),
    DataGrid::Column.new(key: "status", label: "Status", icon: "list-bullets", cell: "Cell::Enumeration", sortable: true,
                         rule: { kind: "enumeration", column: "status", enum_values: %w[ sent open paid canceled ], enum_colors: { "sent" => "info", "open" => "warning", "paid" => "success", "canceled" => "error" } }, editable: true),
    DataGrid::Column.new(key: "placed_on", label: "Date", icon: "calendar-blank", cell: "Cell::Date", sortable: true, rule: { kind: "date", column: "placed_on" }, editable: true),
    DataGrid::Column.new(key: "total", label: "Total", icon: "number-square-one", cell: "Cell::Number", sortable: true, rule: { kind: "decimal", column: "total" }, editable: true),
    DataGrid::Column.new(key: "paid", label: "Paid", icon: "toggle-left", cell: "Cell::Boolean", sortable: true, rule: { kind: "boolean", column: "paid" }, editable: true),
    DataGrid::Column.new(key: "invoice", label: "Invoice", icon: "paperclip", cell: "Cell::File", rule: { kind: "file", column: "invoice", identifier: "invoice" }, editable: true),
    DataGrid::Column.new(key: "items", label: "Items", icon: "arrows-left-right", cell: "Cell::Links", counts: { 1042 => 3, 1041 => 7, 1040 => 1 }, editable: true),
    DataGrid::Column.new(key: "owned_by", label: "Owner", icon: "user", cell: "Cell::Relation", rule: { kind: "relation", column: "owned_by_id", identifier: "owned_by" })
  ].freeze

  private

  def grid_locals(sort: "id", dir: "asc", **editing)
    rows = [
      Order.new(1042, "sent", Date.new(2026, 10, 18), BigDecimal("1240.00"), nil, true, Attachment.new("nf-1042.pdf"), Customer.new("Mariana Souza"), Owner.new("Ana Lima")),
      Order.new(1041, "open", Date.new(2026, 10, 18), BigDecimal("386.50"), nil, false, nil, Customer.new("Padaria Bom Dia"), Owner.new("Rafael Costa")),
      Order.new(1040, "canceled", Date.new(2026, 10, 17), BigDecimal("89.90"), nil, false, nil, nil, Owner.new("Ana Lima"))
    ]
    { dark: false, grid: DataGrid.new(columns: COLUMNS, records: rows, sort:, dir:, default_sort: "id", url: ->(**) { "#" }, row_url: ->(_) { "#" }, label: "Orders", **editing) }
  end
end
