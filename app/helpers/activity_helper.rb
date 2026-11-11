module ActivityHelper
  def activity_label(klass, attribute, value)
    return "—" if value.blank?

    t("listings.catalogs.#{klass.model_name.i18n_key}.#{attribute}.#{value}", default: value.to_s.humanize)
  end

  def activity_actor(event)
    event.actor_label.blank? || event.actor_label == "system" ? t("activity.system") : event.actor_label
  end

  def activity_sentence(event)
    target = event.auditable_label.presence || t("activity.no_target")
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
    event.respond_to?(:outcome) ? activity_label(event.class, :action, event.action) : event.subject.presence || t("activity.no_subject")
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
