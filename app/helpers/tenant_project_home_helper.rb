# The words and destinations of a project's home (`/{identifier}`): each block's rows and tiles, built
# from what the controller read for the person in that project. Nothing here reads data.
module TenantProjectHomeHelper
  STATUSES = { "draft" => :neutral, "publishing" => :accent, "error" => :danger }.freeze

  # Attention: a failed publication opens its model; the drafts open Structure.
  def project_home_attention_rows(project, items)
    items.map do |item|
      scope = "tenant.project_homes.attention.#{item.kind}"
      case item.kind
      when :publication
        model = item.subject
        { title: t("#{scope}.title", model: model.name), caption: [ t("#{scope}.caption", distance: time_ago_in_words(item.at)), model.publication_error.presence ].compact.join(", "),
          href: tenant_model_path(project, model), action: t("#{scope}.action") }
      when :drafts
        { title: t("#{scope}.title", count: item.count), caption: t("#{scope}.caption", model: item.subject.name, distance: time_ago_in_words(item.at)),
          href: tenant_models_path(project), action: t("#{scope}.action") }
      end.merge(tone: item.tone)
    end
  end

  # The three steps of the project with their real state; the current one with its action.
  def project_home_steps(first_steps, project, tables)
    first_steps.steps.map do |step|
      scope = "tenant.homes.first_steps.#{step.key}"
      href = step.key == :records ? (tenant_records_path(project, tables.first.identifier) if tables.any?) : tenant_models_path(project)
      { label: t("#{scope}.label"), hint: t("#{scope}.hint"), done: step.done, action: (href && { label: t("#{scope}.action"), href: }) }
    end
  end

  # The Publication block: the model being published, or the one that failed with its message.
  def project_home_publication(model)
    scope = "tenant.project_homes.publication"
    distance = time_ago_in_words(model.updated_at)
    if model.publication_error?
      { title: t("#{scope}.failed.title", model: model.name), text: t("#{scope}.failed.text", distance:, error: model.publication_error.presence || t("#{scope}.failed.unknown")), tone: :danger }
    else
      { title: t("#{scope}.publishing.title", model: model.name), text: t("#{scope}.publishing.text", distance:), tone: :accent }
    end
  end

  # A published table she reads: its count opens the list, Novo with `create`, the state of a
  # publication running or failed for whoever has `schema`.
  def project_home_table_tile(project, model, stats:, change:, create:, schema:)
    records = t("tenant.homes.show.records", count: stats[:count], formatted: number_with_delimiter(stats[:count]))
    href = tenant_records_path(project, model.identifier)
    { title: model.name, href:, caption: model.identifier, facts: [ { label: records, href: } ], change: (change if change&.dig(:at)),
      summary: records, status: (project_home_status(model) if schema && !model.publication_published?),
      action: ({ label: t("tenant.homes.show.new_record"), name: t("tenant.project_homes.show.new_record", table: model.name), href: new_tenant_record_path(project, model.identifier) } if create) }
  end

  # A table not yet published, for whoever has `schema`: it opens in Structure.
  def project_home_unpublished_tile(project, model, fields:)
    count = t("tenant.project_homes.show.fields", count: fields)
    { title: model.name, href: tenant_model_path(project, model), caption: model.identifier, facts: [ { label: count } ],
      change: { at: model.updated_at }, summary: count, status: project_home_status(model) }
  end

  # Continue: the captions say what each entry is inside the project.
  def project_home_recent_rows(items)
    items.map do |item|
      caption = case item[:kind]
      when :table then t("tenant.project_homes.recents.table")
      when :screen then t("tenant.project_homes.recents.screen")
      else item[:caption]
      end
      { title: item[:label], caption:, href: item[:path], icon: item[:icon], at: item[:at] }
    end
  end

  private
  def project_home_status(model)
    { label: t("tenant.project_homes.status.#{model.publication_status}"), tone: STATUSES.fetch(model.publication_status) }
  end
end
