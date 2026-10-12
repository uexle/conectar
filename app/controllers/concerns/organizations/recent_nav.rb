module Organizations::RecentNav
  extend ActiveSupport::Concern

  COOKIE = :recent_nav
  LIMIT = 5

  included do
    after_action :remember_recent_nav
  end

  private
  def remember_recent_nav
    return unless remember_recent_nav?

    item = helpers.tenant_nav_items.find { |nav| nav[:path] == request.path }
    return if item.blank? || item[:key] == :home

    keys = recent_nav_keys.excluding(item[:key].to_s).unshift(item[:key].to_s).first(LIMIT)
    cookies.signed.permanent[COOKIE] = {
      value: keys.to_json,
      httponly: true,
      same_site: :lax,
      secure: Rails.env.production?
    }
  end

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

  # Prefetch is hover, not opened. Turbo reuses that response on click.
  def remember_recent_nav?
    current_tenant_user &&
      request.get? &&
      request.format.html? &&
      response.successful? &&
      !prefetch_request?
  end

  def prefetch_request?
    purpose = [
      request.headers["Purpose"],
      request.headers["Sec-Purpose"],
      request.headers["X-Sec-Purpose"]
    ].compact.join(" ")
    purpose.match?(/prefetch/i)
  end

  def recent_nav_keys
    raw = cookies.signed[COOKIE]
    return [] if raw.blank?

    parsed = raw.is_a?(String) ? JSON.parse(raw) : raw
    Array(parsed).map(&:to_s)
  rescue JSON::ParserError
    []
  end
end
