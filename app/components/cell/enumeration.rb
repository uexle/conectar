# The value with the dot of its color.
class Cell::Enumeration < Cell::Base
  TONES = { "neutral" => :strong, "info" => :accent_soft, "primary" => :accent, "success" => :success, "warning" => :warning, "error" => :danger }.freeze

  private

  def display
    tone = TONES.fetch(rule.dig(:enum_colors, value.to_s).to_s, :neutral)
    render(Ui::Status.new(tone:)) { value.to_s }
  end
end
