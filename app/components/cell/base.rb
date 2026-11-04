# A DataGrid cell: draws one value of a record by the type of its column. An empty value draws
# nothing.
class Cell::Base < ViewComponent::Base
  def initialize(record:, column:)
    @record = record
    @column = column
  end

  def call = value.nil? ? "".html_safe : display

  private

  def rule = @column.rule
  def kind = Organizations::AttributeKind.fetch(rule[:kind])

  def value
    raw = @record.public_send(rule[:column])
    raw unless kind.empty_value?(raw)
  end

  def display = tag.span(kind.format(value).to_s)
end
