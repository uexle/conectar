# The name of the attached file.
class Cell::File < Cell::Base
  private

  def value
    attachment = @record.public_send(rule[:identifier])
    attachment if attachment.respond_to?(:attached?) && attachment.attached?
  end

  def display = tag.span(value.filename.to_s, class: "block max-w-64 truncate", title: value.filename.to_s)
end
