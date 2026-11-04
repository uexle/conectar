# One cell of a DataGrid, the <td> the server also answers alone after an edit in place. It says to
# the data-grid controller what Enter and a double click do (`data-editor`): `open` the record (the
# first column), edit the value in the cell (`inline`, the form in a <template>), toggle it
# (`boolean`), or open the record panel at `open_url` (`panel`). `update_url` is nil when the person
# cannot edit the record. After a failed save `error:` and `submitted:` draw the form open, with
# the value typed and the message.
class DataGrid::Cell < ViewComponent::Base
  BASE = "relative px-3 #{DataGrid::EDGE} align-middle font-ui text-ui-cell text-ui-text " \
         "focus:outline-2 focus:-outline-offset-2 focus:outline-ui-accent"
  OPEN_LINK = "rounded-ui-sm no-underline hover:underline #{Ui::Base::FOCUS_RING}"
  # Inside the cell on a phone, so the neighbours stay visible; wider than a narrow column from sm up.
  EDITOR = "absolute inset-0 z-10 flex items-center bg-ui-surface px-1 sm:right-auto sm:w-48 sm:min-w-full"
  ERROR = "absolute top-full left-0 z-20 mt-0.5 max-w-64 rounded-ui-md border border-ui-border bg-ui-surface px-2 py-1 " \
          "whitespace-normal text-ui-danger shadow-ui-1"
  TOGGLE = "cursor-pointer"

  # The cell is found by `data-cell`, not by id: when a stream arrives Turbo gives the focus back to
  # the element of the id that had it, and that would pull the focus from the cell the person moved to.
  def self.key(record, column) = "#{record.id}_#{column.key}"
  def self.selector(record, column) = "td[data-cell='#{key(record, column)}']"

  def initialize(record:, column:, first: false, open_url: nil, update_url: nil, frame: nil, tabindex: -1, error: nil, submitted: nil)
    @record = record
    @column = column
    @first = first
    @open_url = open_url
    @update_url = update_url
    @frame = frame
    @tabindex = tabindex
    @error = error
    @submitted = submitted
  end

  private

  def editor
    return "open" if @first
    return "panel" unless @update_url && @column.inline?

    boolean? ? "boolean" : "inline"
  end

  def boolean? = kind == "boolean"
  def kind = @column.rule[:kind]
  def attribute = @column.rule[:column]
  def value = @record.public_send(attribute)
  def error_id = "data_grid_cell_#{self.class.key(@record, @column)}_error"
  def input_id = "data_grid_cell_#{self.class.key(@record, @column)}_input"

  def cell_attributes
    {
      tabindex: @tabindex,
      class: [ BASE, ("text-right" if @column.numeric?), ("cursor-text" if editor == "inline") ],
      data: { data_grid_target: "cell", cell: self.class.key(@record, @column), editor:, open_url: (@open_url unless editor == "inline" || editor == "boolean") }.compact
    }
  end

  def open_link(&)
    link_to(@open_url, class: OPEN_LINK, tabindex: -1, data: { turbo_frame: @frame, turbo_action: "advance" }.compact,
            aria: { label: t("data_grid.open", id: @record.id) }, &)
  end

  # The form of the cell: the attribute alone, sent as the record panel would, with `surface=cell`
  # so the answer is this cell. The CSRF token comes from the page's meta tag (Turbo sends it).
  def form(hidden: false, &)
    form_with(url: @update_url, method: :patch, authenticity_token: false, class: (hidden ? "hidden" : EDITOR), data: { data_grid_form: "" }) do
      safe_join([ hidden_field_tag(:surface, "cell", id: nil), hidden_field_tag(:column, @column.key, id: nil), capture(&) ])
    end
  end

  def control
    name = "record[#{attribute}]"
    current = @error ? @submitted : value
    invalid = { aria: { invalid: true, describedby: error_id } } if @error
    case kind
    when "integer", "decimal"
      render(Ui::NumberInput.new(name:, id: input_id, value: number(current), size: :sm, **invalid.to_h))
    when "enumeration"
      render(Ui::Select.new(name:, id: input_id, options: @column.rule[:enum_values], selected: current, include_blank: !@column.rule[:required], size: :sm, **invalid.to_h))
    else
      render(Ui::Input.new(name:, id: input_id, value: current, size: :sm, **invalid.to_h))
    end
  end

  def number(raw)
    BigDecimal(raw.to_s) if raw.present?
  rescue ArgumentError
    nil
  end

  def toggled = !value
end
