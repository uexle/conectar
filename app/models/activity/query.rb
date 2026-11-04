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
    scope.order(created_at: :desc, id: :desc)
  end

  private

  def filters
    if @kind == :audit
      { category: Array(@query["category"]) & @scope.audit_categories, outcome: Array(@query["outcome"]) & Audit::Trail::OUTCOMES }
    else
      { status: Array(@query["status"]) & SentMailLog::STATUSES }
    end
  end
end
