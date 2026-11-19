# What the person opened last on this host, for Continue on the home: the menus and areas the chrome
# records (app_shell_controller.js) and the records she opened, on their page or in the panel (the
# records controller). Host-only cookie `recent_nav`, newest first: `[[key, unix time], …]`, where a
# record is `record:{model id}:{id}` and the Structure of a project `models:{identifier}`. The first format, a list of keys without the time, is still read.
module Organizations::RecentNav
  COOKIE = :recent_nav
  LIMIT = 6
  RECORD = /\Arecord:(\d+):(\d+)\z/

  # The entries she may still open, newest first: `{ kind:, label:, caption:, path:, icon:, project:, at: }`
  # (`kind` :screen, :table or :record; `project` the identifier of the project the entry belongs to,
  # nil for a screen of the environment; `at` nil for an entry of the first format). A menu that
  # stopped being visible, and a record she no longer reads or that is gone, leave no entry.
  def recent_nav_items
    entries = recent_nav_entries
    records = recent_nav_records(entries.filter_map { |key, _| key.match(RECORD)&.captures&.map(&:to_i) })
    screens = recent_nav_screens
    entries.filter_map do |key, at|
      item = key.match?(RECORD) ? records[key] : screens[key]
      item&.merge(at: at && Time.zone.at(at))
    end
  end

  private
  def remember_recent_record(schema_model, record)
    key = "record:#{schema_model.id}:#{record.id}"
    entries = recent_nav_entries.reject { |entry, _| entry == key }
    persist_recent_nav_entries([ [ key, Time.current.to_i ], *entries ].first(LIMIT))
  end

  # The screens of the sidebar by their key; an area (access, activity) leads to, and shows the icon
  # of, its first readable screen.
  def recent_nav_screens
    visible = helpers.tenant_nav_items
    screens = visible.index_by { |nav| nav[:key] }
    areas = helpers.shell_team_items(screens).filter_map do |area|
      screen = area[:screens].compact.first
      [ area[:key].to_s, { kind: :screen, label: helpers.t("app_shell.nav.#{area[:key]}"), caption: helpers.t("tenant.homes.recents.environment_screen"), path: screen[:path], icon: screen[:icon], project: nil } ] if screen
    end
    project = current_project&.name
    items = visible.reject { |nav| nav[:key] == :home }.to_h do |nav|
      table = nav[:key].start_with?("model_")
      caption = if table then helpers.t("tenant.homes.recents.table", project:)
      elsif nav[:project] then helpers.t("tenant.homes.recents.project_screen", project:)
      else helpers.t("tenant.homes.recents.environment_screen")
      end
      [ (nav[:recent] || nav[:key]).to_s, { kind: table ? :table : :screen, label: helpers.chrome_item_label(nav, "layouts.tenant_sidebar"), caption:, path: nav[:path], icon: nav[:icon], project: nav[:project] } ]
    end
    items.merge(areas.to_h)
  end

  # The records among the entries that she may still read, by key: one query for their models and one
  # for their names (the display field), whatever their number.
  def recent_nav_records(pairs)
    return {} if pairs.empty?

    ids = pairs.group_by(&:first).transform_values { |found| found.map(&:last) }
    models = Organizations::Model.live.catalog.where.not(physical_table_name: [ nil, "" ]).where(id: ids.keys).includes(:project).index_by(&:id)
    rows = Organizations::Model::Entry.rows_across(current_tenant_user, models.values) do |model, scope|
      column = Organizations::Model::Entry.for(model).display_rule&.dig(:column)
      scope.where(id: ids[model.id]).select(Arel.sql(model.id.to_s), :id, column ? scope.arel_table[column] : Arel.sql("NULL"))
    end
    rows.to_h do |model_id, id, value|
      model = models.fetch(model_id)
      entry = Organizations::Model::Entry.for(model)
      label = entry.instantiate({ "id" => id, entry.display_rule&.dig(:column) => value }.compact).display_label
      [ "record:#{model_id}:#{id}", { kind: :record, label:, caption: t("tenant.homes.recents.record", model: model.name),
                                      path: tenant_record_path(model.project, model.identifier, id), icon: "rows", project: model.project.identifier } ]
    end
  end

  def recent_nav_entries
    @recent_nav_entries ||= begin
      parsed = parse_recent_nav_entries(cookies[COOKIE])
      legacy = parse_recent_nav_entries(cookies.signed[COOKIE]) unless parsed
      persist_recent_nav_entries(legacy) if legacy # drop HttpOnly so the chrome can update it
      expire_recent_nav_cookie if parsed.nil? && legacy.nil? && cookies[COOKIE].present?
      parsed || legacy || []
    end
  end

  def parse_recent_nav_entries(raw)
    return if raw.blank?

    parsed = raw.is_a?(String) ? JSON.parse(raw) : raw
    entries = Array(parsed).filter_map do |entry|
      key, at = entry.is_a?(Array) ? entry : [ entry, nil ]
      [ key.to_s, (at if at.is_a?(Integer)) ] if key.is_a?(String) || key.is_a?(Symbol)
    end
    entries.uniq(&:first).first(LIMIT).presence
  rescue JSON::ParserError
    nil
  end

  def persist_recent_nav_entries(entries)
    @recent_nav_entries = entries
    cookies[COOKIE] = {
      value: entries.to_json,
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
