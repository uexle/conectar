# The related record (N:1, 1:1) or the owner as a chip with its name: the display field of the
# related model, else "Model id". The association is preloaded by the listing.
class Cell::Relation < Cell::Base
  private

  def value
    name = rule[:identifier].to_sym
    @record.association(name).reader if @record.class.reflect_on_association(name)
  end

  def display
    label = value.respond_to?(:display_label) ? value.display_label : value.name
    render(Ui::Chip.new) { label }
  end
end
