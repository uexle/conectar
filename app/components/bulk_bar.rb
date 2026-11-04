# The actions on the records selected in a DataGrid: a dark bar that floats at the bottom of the
# grid, centred, while at least one row is selected (the bulk-selection controller shows it and
# fills the forms with `ids[]`). "Edit field" opens a dialog ("Edit 2 records", the count set as it
# opens) with the columns the grid edits in place (`inline?`) and the value by kind; "Delete" sends the records to the trash at once.
# Without `update_url:` or `destroy_url:` (the person cannot) that action is not offered.
class BulkBar < ViewComponent::Base
  ERROR = "bulk_edit_error"
  FORM = "bulk_edit_form"
  # Above the footer, clear of the selection column (Polaris IndexTable, Linear); full width on a phone.
  WRAPPER = "pointer-events-none absolute inset-x-4 bottom-4 z-20 flex justify-center"
  BAR = "pointer-events-auto flex w-full items-center gap-1 rounded-ui-lg bg-ui-text py-1 pr-1 pl-3 font-ui text-ui-cell text-ui-bg shadow-ui-2 sm:w-auto"
  ACTION = "inline-flex h-7 shrink-0 cursor-pointer items-center justify-center gap-1.5 whitespace-nowrap rounded-ui-md px-2.5 " \
           "text-ui-bg hover:bg-ui-bg/15 #{Ui::Base::FOCUS_RING}"

  def initialize(columns:, update_url: nil, destroy_url: nil)
    @columns = columns.select(&:inline?)
    @update_url = update_url
    @destroy_url = destroy_url
  end

  def render? = edits? || @destroy_url.present?

  private

  def edits? = @update_url.present? && @columns.any?

  def ids_field = tag.div(hidden: true, data: { bulk_selection_target: "ids" })

  def submitted = "turbo:submit-end->bulk-selection#submitted"

  def column_options = @columns.map { |column| [ column.label, column.key ] }

  def value_id(column) = "bulk_value_#{column.key}"

  # The value of one column, as the cell edits it; only the chosen column's fieldset is enabled.
  def value_field(column, index)
    tag.fieldset(hidden: !index.zero?, disabled: !index.zero?, data: { bulk_selection_target: "field", column: column.key }) do
      render(Ui::Field.new(label: t("bulk_bar.value"), name: "record[#{column.rule[:column]}]", id: value_id(column))) do |field|
        case column.rule[:kind]
        when "integer", "decimal" then field.with_number_input
        when "enumeration" then field.with_select(options: column.rule[:enum_values], include_blank: !column.rule[:required])
        when "boolean" then field.with_select(options: [ [ t("bulk_bar.yes"), "true" ], [ t("bulk_bar.no"), "false" ] ])
        else field.with_input
        end
      end
    end
  end
end
