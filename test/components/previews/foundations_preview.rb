# Foundations catalog: what style.md decides, drawn from the --ui-* tokens in both themes.
class FoundationsPreview < ViewComponent::Preview
  # @label Color
  def color
    render_with_template(template: "foundations_preview/color")
  end

  # @label Type
  def type
    render_with_template(template: "foundations_preview/type")
  end

  # @label Radius and elevation
  def shape
    render_with_template(template: "foundations_preview/shape")
  end

  # @label Logos
  def logos
    render_with_template(template: "foundations_preview/logos")
  end
end
