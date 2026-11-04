# The record's id, in mono, as the link that opens it.
class Cell::Id < Cell::Base
  def call = tag.span(@record.id, class: "font-ui-mono text-ui-cell text-ui-text-2 tabular-nums")
end
