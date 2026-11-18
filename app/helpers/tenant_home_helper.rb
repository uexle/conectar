# The words and destinations of the environment's home (`/`): each block's rows, built from what the
# controller read for the person. Nothing here reads data the controller did not load.
module TenantHomeHelper
  def tenant_home_greeting(user, now: Time.current)
    period = case now.hour
    when 5...12 then :morning
    when 12...18 then :afternoon
    else :evening
    end
    t("tenant.homes.show.greeting.#{period}", first_name: user.first_name)
  end

  def tenant_home_description(organization, since: nil, steps: nil)
    if since then t("tenant.homes.show.description.return", distance: time_ago_in_words(since))
    elsif steps then t("tenant.homes.show.description.first_steps", count: Organizations::FirstSteps::KEYS.size - steps.done_count)
    else t("tenant.homes.show.description.default", environment: organization.name)
    end
  end

  # Attention: one sentence per item, with its tone, a caption and where it is solved.
  def tenant_home_attention_rows(items)
    items.map do |item|
      scope = "tenant.homes.attention.#{item.kind}"
      case item.kind
      when :publication
        model = item.subject
        { title: t("#{scope}.title", model: model.name), caption: t("#{scope}.caption", distance: time_ago_in_words(item.at), project: model.project.name),
          href: tenant_model_path(model.project, model), action: t("#{scope}.action") }
      when :emails
        { title: t("#{scope}.title", count: item.count), caption: t("#{scope}.caption"), href: tenant_emails_path(status: [ "failed" ]), action: t("#{scope}.action") }
      when :never_signed_in
        people = item.subject
        { title: t("#{scope}.title", count: item.count), caption: t("#{scope}.caption", names: people.first(3).map(&:name).to_sentence),
          href: people.one? ? tenant_users_path(record: people.first.id) : tenant_users_path, action: t("#{scope}.action") }
      when :plan
        row = item.subject.first
        { title: t("#{scope}.title.#{row.key}", count: row.count, limit: row.limit), caption: t("#{scope}.caption.#{row.key}", count: row.limit - row.count),
          href: tenant_settings_path(section: "settings-environment"), action: t("#{scope}.action") }
      end.merge(tone: item.tone)
    end
  end

  # Since the last visit: one row per table with what changed in it, into the Activity filtered by it
  # for whoever reads it; otherwise into the table.
  def tenant_home_since_rows(tables, stats, audit:)
    tables.map do |model|
      changed = stats.dig(model.id, :changed)
      href = audit ? tenant_audit_events_path(model: [ model.id ]) : tenant_records_path(model.project, model.identifier)
      { title: t("tenant.homes.since.title", count: changed, table: model.name), caption: model.project.name, href:, icon: "table",
        action: t(audit ? "tenant.homes.since.activity" : "tenant.homes.since.table") }
    end
  end

  def tenant_home_recent_rows(items)
    items.map do |item|
      { title: item[:label], caption: item[:caption], href: item[:path], icon: item[:icon], at: item[:at] }
    end
  end

  # The first steps with their real state; the current one with its action.
  def tenant_home_steps(first_steps, projects, tables)
    project = projects.first
    first_steps.steps.map do |step|
      scope = "tenant.homes.first_steps.#{step.key}"
      action = tenant_home_step_action(step.key, project, tables.first)
      { label: t("#{scope}.label"), hint: t("#{scope}.hint"), done: step.done, action: (action && { label: t("#{scope}.action"), href: action }) }
    end
  end

  def tenant_home_feed_rows(events)
    events.map do |event|
      { at: event.created_at, text: activity_sentence(event), href: tenant_audit_events_path(record: event.id), actor: tenant_home_actor(event), source: event.source,
        tone: activity_tone(event.outcome), outcome: (t("activity.outcomes.#{event.outcome}") unless event.outcome == "success") }
    end
  end

  private
  # The name for the avatar: a record event's person by id (her current name); another event's label
  # without the e-mail it carries ("Ana Silva (ana@…)"); nobody for the system.
  def tenant_home_actor(event)
    if event.category == "record"
      activity_people[event.actor_id] if event.actor_type == Organizations::User.name
    elsif event.actor_label.present? && event.actor_label != "system"
      event.actor_label.sub(/\s*\([^()]*@[^()]*\)\z/, "")
    end
  end

  def tenant_home_step_action(key, project, table)
    case key
    when :table, :publish then tenant_models_path(project) if project && current_tenant_user.allow?(:schema, :read, project: project.identifier)
    when :records then table ? tenant_records_path(table.project, table.identifier) : (tenant_project_path(project) if project)
    when :person then tenant_users_path(new: 1) if current_tenant_user.allow?(:users, :create)
    when :token then tenant_api_reference_path(table.project, table.identifier) if table
    end
  end
end
