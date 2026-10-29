# The bulk bar under a grid with a box per row: select rows (Shift+click for a range) and the bar
# floats at the bottom of the grid with Edit field and Delete; Esc or ✕ clears. Without an update
# path the bar offers only Delete. Columns and rows are DataGridPreview's fakes.
class BulkBarPreview < ViewComponent::Preview
  def default = render_with_template(template: "bulk_bar_preview/default", locals: bulk_locals)

  def dark = render_with_template(template: "bulk_bar_preview/default", locals: bulk_locals.merge(dark: true))

  def delete_only = render_with_template(template: "bulk_bar_preview/default", locals: bulk_locals(update_url: nil))

  private

  def bulk_locals(update_url: "#")
    order = DataGridPreview::Order
    rows = [
      order.new(1042, "sent", Date.new(2026, 10, 18), BigDecimal("1240.00"), nil, true, nil, DataGridPreview::Customer.new("Mariana Souza"), DataGridPreview::Owner.new("Ana Lima")),
      order.new(1041, "open", Date.new(2026, 10, 18), BigDecimal("386.50"), nil, false, nil, nil, DataGridPreview::Owner.new("Rafael Costa")),
      order.new(1040, "paid", Date.new(2026, 10, 17), BigDecimal("89.90"), nil, false, nil, nil, DataGridPreview::Owner.new("Ana Lima"))
    ]
    columns = DataGridPreview::COLUMNS
    grid = DataGrid.new(columns:, records: rows, sort: "id", dir: "asc", default_sort: "id", url: ->(**) { "#" }, row_url: ->(_) { "#" },
                        label: "Orders", update_url: ->(_) { "#" }, edit_url: ->(_) { "#" }, selectable: true)
    { dark: false, grid:, bar: BulkBar.new(columns:, update_url:, destroy_url: "#") }
  end
end
