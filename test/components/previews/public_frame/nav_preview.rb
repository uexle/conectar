# The public navigation: 64 px with the links from md, 56 px with Create account and the menu below.
# The menu button opens the full sheet.
class PublicFrame::NavPreview < ViewComponent::Preview
  def visitor = render(PublicFrame::Nav.new(signed_in: false, current: :docs))

  def signed_in = render(PublicFrame::Nav.new(signed_in: true, current: :docs))

  # No current item: the landing (#536).
  def no_current = render(PublicFrame::Nav.new(signed_in: false))
end
