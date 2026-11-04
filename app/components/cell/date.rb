# Date and date-time in the locale's format.
class Cell::Date < Cell::Base
  private

  def display = tag.span(kind.format(value), class: "tabular-nums")
end
