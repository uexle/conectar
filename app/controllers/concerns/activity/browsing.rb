# The same activity area on both surfaces, each controller supplying its persistence and resource.
module Activity::Browsing
  extend ActiveSupport::Concern

  included do
    helper_method :activity_kind, :activity_query, :activity_list_path, :activity_page_path, :activity_allowed?, :activity_tabs, :activity_people, :activity_models
  end

  def index
    scope = Activity::Query.new(activity_scope, kind: activity_kind, query: activity_query).records
    @page = Formable::Page.new(scope, page: params[:page], per: 50)
    @events = @page.records.to_a
    if params[:record].present?
      @event = activity_scope.find_by(id: params[:record])
      @missing = @event.nil?
    end
    load_activity_context
    render "activity/index"
  end

  def show
    @event = activity_scope.find(params[:id])
    load_activity_context
    render "activity/show"
  end

  private

  def activity_categories = activity_scope.audit_categories

  # Current names by person id for events that keep no actor label; only the tenant's record history has them.
  def activity_people = {}

  # Current model and project names by model id, for the events that name a record by its model; only the tenant's record history.
  def activity_models = {}

  def activity_allowed?(resource) = permission_user.allow?(resource, :read, **permission_context)

  def activity_tabs
    [ { key: :audit, resource: :audit }, { key: :emails, resource: :emails } ].select { |tab| activity_allowed?(tab[:resource]) }
  end

  def activity_list_path(kind = activity_kind, **query)
    public_send("#{activity_host}_#{kind == :audit ? 'audit_events' : 'emails'}_path", **query)
  end

  def activity_page_path(event, **query)
    public_send("#{activity_host}_#{activity_kind == :audit ? 'audit_event' : 'email'}_path", event, **query)
  end

  def activity_query
    query = params.permit(:q, :page, category: [], outcome: [], status: []).to_h.symbolize_keys.compact_blank
    # Bookmarks from the catalog-based list accepted a scalar filter or filter[column].
    column = activity_kind == :audit ? :category : :status
    legacy = params[:filter]
    legacy = legacy[column] if legacy.respond_to?(:permit)
    query[column] ||= Array(legacy).map(&:to_s).presence
    query.compact
  end

  def load_activity_context
    @filters = if activity_kind == :audit
      [ { param: :category, label: t("activity.category"), options: activity_categories.map { |value| [ helpers.activity_label(activity_scope, :category, value), value ] } },
        { param: :outcome, label: t("activity.outcome"), options: Audit::Trail::OUTCOMES.map { |value| [ t("activity.outcomes.#{value}"), value ] } } ]
    else
      [ { param: :status, label: t("activity.outcome"), options: SentMailLog::STATUSES.map { |value| [ t("activity.outcomes.#{value}"), value ] } } ]
    end
    if @event && @events
      index = @events.index { |event| event.id == @event.id }
      @previous_event = @events[index - 1] if index && index.positive?
      @next_event = @events[index + 1] if index
    end
  end
end
