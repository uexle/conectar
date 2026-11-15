# Read-only browsing of an audit trail or sent-mail log, independent of Formable's model catalog.
class Activity::Query
  def initialize(scope, kind:, query: {})
    @scope = scope
    @kind = kind
    @query = query.to_h.stringify_keys
  end

  def records
    scope = @scope.all
    if @query["q"].present?
      columns = @kind == :audit ? %w[ action actor_label auditable_label outcome ] : %w[ to_address subject mailer ]
      search = "%#{@scope.sanitize_sql_like(@query["q"])}%"
      scope = scope.where(columns.map { |column| "#{column} LIKE :q ESCAPE '\\'" }.join(" OR "), q: search)
    end
    filters.each do |column, values|
      scope = scope.where(column => values) if values.any?
    end
    scope = record_filters(scope) if @kind == :audit
    scope.order(created_at: :desc, id: :desc)
  end

  private

  # Only the tenant sends these: the record history by project and model ids, and a record only
  # within exactly one model.
  def record_filters(scope)
    projects, models = Array(@query["project"]), Array(@query["model"])
    return scope if projects.empty? && models.empty?

    scope = scope.where(category: "record")
    scope = scope.where(project_id: projects) if projects.any?
    scope = scope.where(model_id: models) if models.any?
    scope = scope.where(auditable_id: @query["auditable_id"]) if models.one? && @query["auditable_id"].present?
    scope
  end

  def filters
    if @kind == :audit
      { category: Array(@query["category"]) & @scope.audit_categories, outcome: Array(@query["outcome"]) & Audit::Trail::OUTCOMES }
    else
      { status: Array(@query["status"]) & SentMailLog::STATUSES }
    end
  end
end
