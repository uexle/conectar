module Organizations::RecentNav
  COOKIE = :recent_nav
  LIMIT = 5

  def recent_nav_items
    catalog = helpers.tenant_nav_items.index_by { |nav| nav[:key].to_s }
    recent_nav_keys.filter_map do |key|
      item = catalog[key]
      next if item.blank? || item[:key] == :home

      {
        label: helpers.chrome_item_label(item, "layouts.tenant_sidebar"),
        path: item[:path],
        icon: item[:icon]
      }
    end
  end

  private
  def recent_nav_keys
    parsed = parse_recent_nav_keys(cookies[COOKIE])
    return parsed if parsed

    legacy = parse_recent_nav_keys(cookies.signed[COOKIE])
    persist_recent_nav_keys(legacy) if legacy # drop HttpOnly so the chrome can update it
    return legacy if legacy

    expire_recent_nav_cookie if cookies[COOKIE].present?
    []
  end

  def parse_recent_nav_keys(raw)
    return if raw.blank?

    parsed = raw.is_a?(String) ? JSON.parse(raw) : raw
    keys = Array(parsed).map(&:to_s).first(LIMIT)
    keys.presence
  rescue JSON::ParserError
    nil
  end

  def persist_recent_nav_keys(keys)
    cookies[COOKIE] = {
      value: keys.to_json,
      httponly: false,
      same_site: :lax,
      secure: Rails.env.production?,
      expires: 1.year.from_now
    }
  end

  def expire_recent_nav_cookie
    cookies.delete(COOKIE, httponly: true, same_site: :lax, secure: Rails.env.production?)
  end
end
