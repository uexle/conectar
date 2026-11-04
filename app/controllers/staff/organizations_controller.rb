class Staff::OrganizationsController < StaffController
  require_permission "organizations"

  AUDIT_TIMELINE_SIZE = 20
  TABS = { "all" => nil, "success" => [ "success" ], "creating" => %w[ requested processing canceling ], "error" => [ "error" ], "canceled" => [ "canceled" ] }.freeze
  helper_method :organization_query, :organization_tab

  def index
    load_list
    if params[:record].present?
      @organization = Platform::Organization.includes(:created_by).find_by(id: params[:record])
      @missing = @organization.nil?
      load_audit if @organization
    end
  end

  def show
    @organization = Platform::Organization.includes(:created_by).find(params[:id])
    load_audit
  end

  private
  def organization_query = params.permit(:q, :tab, :filter, :sort, :dir, :page, filter: { status: [] }).to_h.symbolize_keys.compact_blank
  def organization_tab = TABS.key?(params[:tab]) ? params[:tab] : "all"

  def load_list
    scope = Platform::Organization.includes(:created_by)
    @counts = Platform::Organization.group(:status).count
    if params[:q].present?
      query = "%#{Platform::Organization.sanitize_sql_like(params[:q])}%"
      scope = scope.joins(:created_by).where("platform_organizations.name LIKE :q ESCAPE '\\' OR slug LIKE :q ESCAPE '\\' OR platform_users.email LIKE :q ESCAPE '\\' OR platform_users.first_name LIKE :q ESCAPE '\\' OR platform_users.last_name LIKE :q ESCAPE '\\'", q: query)
    end
    statuses = TABS[organization_tab]
    legacy = params[:filter]
    legacy = legacy[:status] if legacy.respond_to?(:permit)
    legacy = Array(legacy).select { |value| Platform::Organization::STATUSES.include?(value) }
    statuses = legacy if legacy.any?
    scope = scope.where(status: statuses) if statuses
    sort = %w[id name slug status plan].include?(params[:sort]) ? params[:sort] : "id"
    @page = Formable::Page.new(scope.order(sort => (params[:dir] == "desc" ? :desc : :asc)), page: params[:page], per: 50)
    @organizations = @page.records.to_a
    @rows = @organizations.map do |organization|
      { id: organization.id, url: staff_organizations_path(**organization_query, record: organization.id), cells: {
        organization: { name: organization.name, detail: organization.slug },
        status: { text: I18n.t("organization_screens.status.#{organization.status}"), tone: organization.success? ? :success : organization.errored? ? :danger : :neutral },
        plan: I18n.t("organization_screens.plans.#{organization.plan}"), owner: organization.created_by.email,
        created: I18n.l(organization.created_at.to_date) } }
    end
  end

  def load_audit
    return unless current_platform_user.allow?(:audit, :read)

    @audit_events = Platform::AuditEvent.for_organization(@organization).order(created_at: :desc, id: :desc).limit(AUDIT_TIMELINE_SIZE).load
  end
end
