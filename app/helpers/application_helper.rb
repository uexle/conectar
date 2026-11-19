module ApplicationHelper
  # The account's, else a visitor's cookie on the apex (Localizable), else the system's.
  def current_appearance
    user = Current.organizations_user || Current.platform_user
    user&.appearance.presence || Localizable.visitor_preference(request, :appearance) || AccountProfile::DEFAULT_APPEARANCE
  end

  # The page's landmark: a `div` inside the AppShell's `main#main`, so there is only one `main`.
  def page_main(**options, &)
    tag.div(**options, &)
  end

  def html_theme
    case current_appearance
    when "light" then "conectar"
    when "dark" then "conectar-dark"
    end
  end
end
