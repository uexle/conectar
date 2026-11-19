# The public frame of the portal around a page: the navigation, the 1248 px container with its side
# hairlines (from lg) and the graphite footer. Resize the preview to 375 for the narrow bar.
class PublicFramePreview < ViewComponent::Preview
  def visitor = render_with_template(template: "public_frame_preview/frame", locals: { signed_in: false })

  def signed_in = render_with_template(template: "public_frame_preview/frame", locals: { signed_in: true })
end
