module ApplicationHelper
  def current_appearance
    user = Current.organizations_user || Current.platform_user
    user&.appearance.presence || AccountProfile::DEFAULT_APPEARANCE
  end

  # The page's landmark: a `div` inside the AppShell's `main#main`, so there is only one `main`.
  # The section a SettingsLayout shows below `sm`, where its sections are tabs: SettingsSection hides
  # the others there. Set by the layout before its content renders; nil outside one.
  attr_accessor :narrow_settings_section

  # Whether the section (or the form around it) with this id waits behind another tab below `sm`.
  def narrow_settings_hidden?(id) = narrow_settings_section.present? && id.present? && id != narrow_settings_section

  def page_main(**options, &)
    tag.div(**options, &)
  end

  def html_theme
    case current_appearance
    when "light" then "conectar"
    when "dark" then "conectar-dark"
    end
  end

  def lockup_src(surface)
    appearance = current_appearance
    return if appearance == "system"

    if surface.to_sym == :dark
      appearance == "dark" ? "/brand/full-logo-dark.svg" : "/brand/full-logo-dark-monotone.svg"
    elsif appearance == "dark"
      "/brand/full-logo-dark.svg"
    else
      "/brand/full-logo-light.svg"
    end
  end
end
