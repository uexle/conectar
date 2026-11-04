# Text on one line; the whole text in the title when it does not fit.
class Cell::Text < Cell::Base
  private

  def display = tag.span(value, class: "block max-w-64 truncate", title: value)
end
