module ApplicationHelper
  def current_appearance
    user = Current.organizations_user || Current.platform_user
    user&.appearance.presence || AccountProfile::DEFAULT_APPEARANCE
  end

  def new_interface?
    Rails.configuration.x.new_interface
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

  def mark_src(surface = :dark)
    appearance = current_appearance
    return if appearance == "system"

    if surface.to_sym == :dark
      appearance == "dark" ? "/brand/logo-dark.svg" : "/brand/logo-dark-monotone.svg"
    elsif appearance == "dark"
      "/brand/logo-dark.svg"
    else
      "/brand/logo-light.svg"
    end
  end
end
