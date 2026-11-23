# The footer of the landing and the public guide, on the graphite band in both themes.
class PublicFrame::FooterPreview < ViewComponent::Preview
  def visitor = render(PublicFrame::Footer.new(signed_in: false))

  def signed_in = render(PublicFrame::Footer.new(signed_in: true))
end
