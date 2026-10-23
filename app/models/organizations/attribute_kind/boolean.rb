class Organizations::AttributeKind::Boolean < Organizations::AttributeKind
  VALUES = %w[ true false ].freeze

  def column_type = :boolean
  def accepts_default? = true
  def presence_checked? = false
  def catalog_labeled? = true
  def input_field = :check_box

  def literal_valid?(value, enum_values: []) = VALUES.include?(value)

  def filter_values(enum_values: []) = VALUES
  def filter_label(value) = format(value.to_s == "true")

  def format(value) = value ? I18n.t("listings.yes") : I18n.t("listings.no")

  private
  def cast_json_value(value) = value == true || value == false ? value : :invalid
end
