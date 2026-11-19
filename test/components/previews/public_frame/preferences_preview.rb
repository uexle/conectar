# The theme and language buttons: the theme's CSS shows the sun in light and the moon in dark; the
# globe shows the current language and sends the other one.
class PublicFrame::PreferencesPreview < ViewComponent::Preview
  def english = render(PublicFrame::Preferences.new(id: "preview-en", locale: "en"))

  def portuguese = render(PublicFrame::Preferences.new(id: "preview-pt", locale: "pt-BR"))
end
