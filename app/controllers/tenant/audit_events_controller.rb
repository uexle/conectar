class Tenant::AuditEventsController < TenantController
  include Activity::Browsing

  require_permission "audit"

  private
  def activity_kind = :audit
  def activity_host = :tenant

  # The record history (`record.*`) enters only through the reader's authorized relation
  # (Organizations::RecordHistory), with the redacted `metadata` and `diff` it returns: a UNION ALL by
  # its own columns, so search, filters, count, pagination, `?record=` and `/audit/{id}` read only what
  # the reader may read. Never re-read by id from the table: that row has no redaction.
  def activity_scope
    @activity_scope ||= begin
      columns = Organizations::AuditEvent.column_names.map { |name| Organizations::AuditEvent.connection.quote_column_name(name) }.join(", ")
      others = Organizations::AuditEvent.where.not(category: "record").select(columns)
      history = record_history.select(columns)
      Organizations::AuditEvent.from("(#{others.to_sql} UNION ALL #{history.to_sql}) AS #{Organizations::AuditEvent.quoted_table_name}").readonly
    end
  end

  def record_history = @record_history ||= Organizations::RecordHistory.new(current_tenant_user).events

  # Project and model ids, and a record only within exactly one model; the form sends the record as a list.
  def activity_query
    @activity_query ||= super.tap do |query|
      query.merge!(params.permit(project: [], model: []).to_h.symbolize_keys.transform_values(&:compact_blank).compact_blank)
      record = params[:auditable_id]
      record = record.first if record.is_a?(Array)
      query[:auditable_id] = record if record.is_a?(String) && record.present? && query[:model]&.one?
    end
  end

  # These events keep no actor label (ADR 0005): the people of the page and the open sheet, in one query.
  def activity_people
    @activity_people ||= helpers.record_history_people([ *@events, @event ].compact.select { |event| event.category == "record" })
  end

  # The models of the events the reader may read, by their current name and project: one query for
  # the filters and for naming every `record.*` of the page and the sheet ("Order #1").
  def activity_models
    @activity_models ||= Organizations::Model.joins(:project).where(id: record_history.distinct.select(:model_id))
      .pluck("organizations_models.id", "organizations_models.name", "organizations_projects.id", "organizations_projects.name")
      .to_h { |id, name, project_id, project| [ id, { name:, project_id:, project: } ] }
  end

  # Project and model options: only those with an event the reader may read, by their current name;
  # a model shows its project beside it.
  def load_activity_context
    super
    projects = activity_models.values.map { |model| [ model[:project], model[:project_id].to_s ] }.uniq.sort
    models = activity_models.map { |id, model| [ model[:name], id.to_s, model[:project] ] }.sort
    chosen = activity_models[activity_query[:model]&.first.to_i]
    record = activity_query[:auditable_id]
    @filters += [
      { param: :project, clear: %i[ model auditable_id ], label: t("activity.project"), options: projects },
      { param: :model, clear: %i[ auditable_id ], label: t("activity.model"), options: models },
      { param: :auditable_id, label: t("activity.record"), options: [],
        labels: (record && chosen ? { record => "#{chosen[:name]} ##{record}" } : {}) }
    ]
  end
end
