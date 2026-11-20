# Full public composition in the portal frame. The root route still renders the published landing.
class LandingPreview < ViewComponent::Preview
  def visitor = page(signed_in: false, locale: :en)
  def visitor_in_portuguese = page(signed_in: false, locale: :"pt-BR")
  def signed_in = page(signed_in: true, locale: :en)
  def product_windows = render_with_template(template: "landing_preview/windows")

  private

  def page(**locals)
    render_with_template(template: "landing_preview/page", locals:)
  end
end
