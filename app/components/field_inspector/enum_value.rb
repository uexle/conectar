# One value of an enumeration in the inspector: a swatch that opens the colors (radios, so only the
# color shows, its name is the label) and the name. An applied value keeps its name (only appending
# grows the list) and still changes color.
class FieldInspector::EnumValue < ViewComponent::Base
  def initialize(entry:, index:, locked:, disabled:)
    @entry = entry
    @index = index
    @locked = locked
    @disabled = disabled
  end

  private

  def prefix = "organizations_model_attribute[enum_values][#{@index}]"

  def color = Organizations::ModelAttribute::ENUM_COLORS.include?(@entry["color"]) ? @entry["color"] : "ghost"

  def color_name(name) = t("model_builder.enum_colors.#{name}")

  # `__INDEX__` in the template row; schema-enum swaps it for the new row's own.
  def popover_id = "enum-color-#{@index}"

  def removable? = !@locked && !@disabled
end
