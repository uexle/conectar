# The person's sheet beside the list (P6), at 480 px: reading it, on its own page, loading and failing.
class DetailPanelPreview < ViewComponent::Preview
  def default = render_with_template(locals: { surface: :panel })

  def empty = render_with_template(template: "detail_panel_preview/default", locals: { surface: :page })

  def loading = render_with_template

  def error = render_with_template
end
