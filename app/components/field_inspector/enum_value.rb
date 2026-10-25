# One value of an enumeration in the inspector: the dot of its color, the name and the color. An
# applied value keeps its name (only appending grows the list) and still changes color.
class FieldInspector::EnumValue < ViewComponent::Base
  def initialize(entry:, index:, locked:, disabled:)
    @entry = entry
    @index = index
    @locked = locked
    @disabled = disabled
  end

  private

  def prefix = "organizations_model_attribute[enum_values][#{@index}]"

  def color = @entry["color"].presence || "ghost"

  def color_options = Organizations::ModelAttribute::ENUM_COLORS.map { |name| [ t("model_builder.enum_colors.#{name}"), name ] }

  def removable? = !@locked && !@disabled
end
