# Os valores de um atributo de enumeração: cada um com a sua cor, sem repetir nome. Depois de
# aplicado, a lista só cresce no fim (os nomes viram dado gravado); a cor muda à vontade.
module Organizations::ModelAttribute::Enumeration
  extend ActiveSupport::Concern

  ENUM_COLORS = Formable::Catalog::ENUM_COLORS

  included do
    validate :enumeration_values
    validate :applied_enum_values_only_grow
  end

  def enum_entries
    Array(enum_values).filter_map { |item| parse_enum_entry(item) }
  end

  def enum_value_names
    enum_entries.map { |entry| entry["value"] }
  end

  def enum_color_map
    enum_entries.to_h { |entry| [ entry["value"], entry["color"] ] }
  end

  private
  def enumeration_values
    return unless kind == "enumeration"

    names = enum_value_names
    if names.empty?
      errors.add(:enum_values, :blank)
    elsif names.uniq.size != names.size
      errors.add(:enum_values, :taken)
    end
  end

  def applied_enum_values_only_grow
    return if new_record? || applied_at.blank? || kind != "enumeration"
    return unless will_save_change_to_enum_values?

    previous = Array(attribute_in_database("enum_values"))
    old_names = previous.filter_map { |item| parse_enum_entry(item)&.fetch("value") }
    return if enum_value_names.first(old_names.size) == old_names

    errors.add(:enum_values, :append_only)
  end

  def parse_enum_entry(item)
    if item.respond_to?(:to_unsafe_h) || item.is_a?(Hash)
      item = item.to_unsafe_h if item.respond_to?(:to_unsafe_h)
      item = item.stringify_keys
      value = item["value"].to_s.strip
      return if value.blank?

      { "value" => value, "color" => sanitize_enum_color(item["color"]) }
    else
      value = item.to_s.strip
      return if value.blank?

      { "value" => value, "color" => "ghost" }
    end
  end

  def sanitize_enum_color(color)
    color = color.to_s
    ENUM_COLORS.include?(color) ? color : "ghost"
  end
end
