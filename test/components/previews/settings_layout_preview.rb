# The composition of Account and Settings: reading it, without sections, while saving and with a 422.
class SettingsLayoutPreview < ViewComponent::Preview
  def default = render_with_template

  def empty = render_with_template

  def loading = render_with_template(template: "settings_layout_preview/default", locals: { loading: true })

  def error = render_with_template
end
