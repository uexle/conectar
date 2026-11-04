# One section of a settings page: its rows and footer, with no rows, while saving and with a 422.
class SettingsSectionPreview < ViewComponent::Preview
  def default = render_with_template

  def empty = render(SettingsSection.new(title: "Groups", description: "Your access comes from here.")) { render(SettingsSection::Row.new(hint: "You do not belong to any group yet.")) }

  def loading = render_with_template(template: "settings_section_preview/default", locals: { loading: true })

  def error = render_with_template
end
