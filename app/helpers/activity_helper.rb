module ActivityHelper
  def activity_label(klass, attribute, value)
    return "—" if value.blank?

    t("listings.catalogs.#{klass.model_name.i18n_key}.#{attribute}.#{value}", default: value.to_s.humanize)
  end

  def activity_actor(event)
    return activity_record_actor(event) if event.try(:category) == "record"

    event.actor_label.blank? || event.actor_label == "system" ? t("activity.system") : event.actor_label
  end

  # A `record.*` event keeps no actor label (ADR 0005): the person's current name, resolved for the
  # whole page in one query (`activity_people`).
  def activity_record_actor(event)
    return t("activity.system") unless event.actor_type == Organizations::User.name && event.actor_id

    activity_people.fetch(event.actor_id) { t("history_timeline.removed_person") }
  end

  def activity_sentence(event)
    target = activity_target(event) || t("activity.no_target")
    actor = activity_actor(event)
    key = "activity.self_sentences.#{event.action}"
    key = "activity.sentences.#{event.action}" unless (actor == target || event.auditable_label.blank?) && I18n.exists?(key)
    t(key, actor:, target:)
  end

  def activity_rows(events)
    events.map do |event|
      audit = event.respond_to?(:outcome)
      result = audit ? event.outcome : event.status
      { id: event.id, at: event.created_at, url: activity_list_path(**activity_query, record: event.id),
        text: (audit ? activity_sentence(event) : t("activity.mail_sentence", recipient: event.to_address, subject: event.subject.presence || t("activity.no_subject"))),
        source: (audit ? event.source : event.mailer), outcome: result,
        outcome_label: t("activity.outcomes.#{result}"), tone: activity_tone(result) }
    end
  end

  def activity_title(event)
    return t("activity.record_titles.#{event.action.delete_prefix("record.")}", record: activity_target(event), default: activity_label(event.class, :action, event.action)) if activity_record?(event)

    event.respond_to?(:outcome) ? activity_label(event.class, :action, event.action) : event.subject.presence || t("activity.no_subject")
  end

  def activity_record?(event) = event.try(:category) == "record"

  # What the event acts on: a `record.*` by its model's current name and id ("Order #1"), resolved for
  # the page in one query (`activity_models`); the recorded label otherwise, or when the model is gone.
  def activity_target(event)
    model = activity_models[event.model_id] if activity_record?(event)
    model ? "#{model[:name]} ##{event.auditable_id}" : event.auditable_label.presence
  end

  # The History tab of the record of a `record.*`, only when the reader may open that record: its model
  # published, `read` on it and its project, the record there and in the reader's scope. Open sheet only.
  def activity_record_path(event)
    return unless activity_record?(event) && controller.is_a?(TenantController)

    @activity_record_paths ||= {}
    @activity_record_paths.fetch(event.id) do
      model = Organizations::Model.live.includes(:project).find_by(id: event.model_id, project_id: event.project_id)
      readable = model&.physical_table_name.present? &&
        Organizations::Model::Entry.for(model).visible_to(current_tenant_user, model, action: :read).exists?(event.auditable_id)
      @activity_record_paths[event.id] = (tenant_record_path(model.project, model.identifier, event.auditable_id, tab: RecordPage::HISTORY) if readable)
    end
  end

  # The Record of a `record.*` sheet: its label, a link when the reader may open it, and its project.
  def activity_record_reference(event)
    label = activity_target(event) || "—"
    path = activity_record_path(event)
    link = path ? render(Ui::Link.new(href: path, data: { turbo_frame: "_top" })) { label } : label
    project = activity_models.dig(event.model_id, :project)
    project ? safe_join([ link, tag.span(t("activity.in_project", project:), class: "text-ui-caption text-ui-text-3") ], " ") : link
  end

  # The Changes of a `record.*` sheet: the same card as the History tab, by today's catalog of its model.
  def activity_record_changes(event)
    model = Organizations::Model.live.find_by(id: event.model_id)
    entry_class = Organizations::Model::Entry.for(model) if model&.physical_table_name.present?
    HistoryChanges.new(event:, entry_class:, people: activity_people, links: record_history_links([ event ]))
  end

  # A row of HistoryTimeline (summary) for an event of the admin: the actor without "(equipe)" (the
  # avatar says it), the list's sentence (or the action's label when it has none), the outcome only
  # when it is not a success, and the event's sheet.
  def activity_history_entry(event, href:)
    system = event.actor_label.blank? || event.actor_label == "system"
    actor = system ? t("activity.system") : event.actor_label.sub(/ \([^)]*\)\z/, "")
    full = activity_actor(event)
    sentence = activity_sentence(event) if I18n.exists?("activity.sentences.#{event.action}")
    rest = sentence&.start_with?(full) ? sentence.delete_prefix(full).strip : nil
    rest ||= [ "·", activity_label(event.class, :action, event.action) ].join(" ")
    status = render(Ui::Status.new(tone: activity_tone(event.outcome))) { t("activity.outcomes.#{event.outcome}") } unless event.outcome == "success"
    { actor:, person: !system, sentence: rest, href:, status: }
  end

  def activity_tone(result)
    { "success" => :success, "sent" => :success, "failure" => :danger, "failed" => :danger, "denied" => :warning }.fetch(result, :neutral)
  end

  # Only link historical references when the current surface can read that resource and it still exists.
  # The label remains the snapshot, even after a rename. Resolve only for the open detail, never per row.
  def activity_reference(event, actor: false)
    prefix = actor ? "actor" : "auditable"
    label = actor ? activity_actor(event) : event.auditable_label.presence || "—"
    type = event.public_send("#{prefix}_type")
    id = event.public_send("#{prefix}_id")
    host = controller.is_a?(TenantController) ? :tenant : :staff
    namespace = host == :tenant ? "Organizations" : "Platform"
    resources = { "User" => [ host == :tenant ? :users : :platform_users, :user ], "Group" => [ :groups, :group ],
                  "Role" => [ :roles, :role ], "Project" => [ :projects, :project ], "Organization" => [ :organizations, :organization ] }
    name = type.to_s.delete_prefix("#{namespace}::")
    resource, route = resources[name] if type == "#{namespace}::#{name}"
    owner = type.safe_constantize if resource && id && activity_allowed?(resource)
    if host == :tenant && owner.respond_to?(:visible_to)
      owner = name == "Project" ? owner.visible_to(current_tenant_user, resource:, action: :read) : owner.visible_to(current_tenant_user, action: :read)
    end
    if owner.respond_to?(:exists?) && owner.exists?(id)
      route = :project_show if host == :tenant && name == "Project"
      render(Ui::Link.new(href: public_send("#{host}_#{route}_path", id), data: { turbo_frame: "_top" })) { label }
    else
      label
    end
  end
end
