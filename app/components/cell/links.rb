# How many records an N:N links to, counted for the page at once.
class Cell::Links < Cell::Base
  def call = tag.span(@column.counts.fetch(@record.id, 0), class: "tabular-nums")
end
