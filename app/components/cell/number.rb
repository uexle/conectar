# Integer and decimal in the locale's format; the column aligns them right.
class Cell::Number < Cell::Base
  private

  def display = tag.span(kind.format(value), class: "tabular-nums")
end
