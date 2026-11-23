# The project's home (`/{identifier}`): what needs the person in this project, its tables (the main
# block), where she continues and what changed, in blocks composed by her permissions in this
# project. Everything is cut by the project of the path, never by the `project_identifier` cookie; a
# block she has no permission for is neither drawn nor read. Nothing is stored but host-only cookies
# (`recent_nav`, and the dismissed first steps of each project, written by the browser).
class Tenant::ProjectHomesController < TenantController
  include Organizations::HomeActivity

  FIRST_STEPS_COOKIE = "project_first_steps_dismissed_%s"
  PENDING = %w[ publishing error ].freeze
  ACTIVITY_LIMIT = 8
  TEAM_AVATARS = 4

  def self.first_steps_cookie(project) = format(FIRST_STEPS_COOKIE, project.identifier)

  def show
    @project = Organizations::Project.find_by!(identifier: params[:project_identifier])
    unless current_tenant_user.permitted_project?(@project.identifier)
      render "forbidden", status: :forbidden
      return
    end

    @schema = allow?(:schema)
    @attention = @schema ? Organizations::Attention.new(current_tenant_user, project: @project).items : []
    load_tables
    load_first_steps if @schema
    @publication = @project.models.catalog.where(publication_status: PENDING).order(updated_at: :desc, id: :desc).first if @schema
    @recents = recent_nav_items.select { |item| item[:project] == @project.identifier }
    load_api if current_tenant_user.allow?(:api, :read, project: "*")
    load_team if current_tenant_user.allow?(:users, :read)
    load_activity if current_tenant_user.allow?(:audit, :read)
    @access = access_sentence unless @schema
  end

  private
  def allow?(resource, action = :read, **context) = current_tenant_user.allow?(resource, action, project: @project.identifier, **context)

  # The published tables she reads here, with their count and last change, in one query; with
  # `schema`, also the drafts and failed ones not yet published, with their number of fields.
  def load_tables
    models = @project.models.live.catalog.where.not(physical_table_name: [ nil, "" ]).order(:name).to_a
    models.each { |model| model.project = @project }
    rows = Organizations::Model::Entry.rows_across(current_tenant_user, models) do |model, scope|
      scope.unscope(:order).select(Arel.sql(model.id.to_s), Arel.sql("COUNT(*)"), Arel.sql("MAX(updated_at)"))
    end
    time = ActiveRecord::Type.lookup(:datetime)
    @table_stats = rows.to_h { |id, count, at| [ id, { count:, at: time.deserialize(at) } ] }
    @tables = models.select { |model| @table_stats.key?(model.id) }
    @latest_change = current_tenant_user.allow?(:audit, :read) ? latest_changes(@tables) : {}
    return unless @schema

    @unpublished = @project.models.catalog.where(published_at: nil).order(:name).to_a
    @fields = Organizations::ModelAttribute.where(model_id: @unpublished.map(&:id)).group(:model_id).count
  end

  # Who last changed each table and when, from the Activity she reads: one query for the latest
  # event of each table, one for them and one for the names.
  def latest_changes(models)
    return {} if models.empty?

    latest = visible_activity.where(category: "record", model_id: models.map(&:id)).group(:model_id).maximum(:id)
    events = latest.any? ? visible_activity.where(id: latest.values).to_a : []
    people = helpers.record_history_people(events)
    events.to_h { |event| [ event.model_id, { at: event.created_at, name: people[event.actor_id] } ] }
  end

  def load_first_steps
    return if cookies[self.class.first_steps_cookie(@project)].present?

    steps = Organizations::FirstSteps.new(project: @project)
    @first_steps = steps unless steps.complete?
  end

  def load_api
    settings = Organizations::Setting[:access]
    @api = { url: "#{request.base_url}/api/projects/#{@project.identifier}", path: "/api/projects/#{@project.identifier}",
             jwt: settings.jwt_enabled, basic: settings.basic_enabled }
  end

  # The people of the groups that open this project (a permission here or in every project), among
  # the ones she sees.
  def load_team
    groups = Organizations::Group.joins(roles: :permissions).where(organizations_permissions: { project: [ @project.identifier, "*" ] })
      .where.not(organizations_permissions: { resource: Organizations::Checker::TENANT_WIDE_RESOURCES }).distinct
    members = Organizations::Membership.where(group_id: groups.select(:id)).select(:organizations_user_id)
    people = Organizations::User.visible_to(current_tenant_user, action: :read).where(id: members)
    @team = { count: people.count, names: people.order(:first_name, :last_name).limit(TEAM_AVATARS).map(&:name), groups: groups.count }
  end

  def load_activity
    @activity = visible_activity.where(project_id: @project.id).order(created_at: :desc, id: :desc).limit(ACTIVITY_LIMIT).to_a
  end

  # What the person may do in this project, in the sentences of her sheet (D3).
  def access_sentence
    groups = current_tenant_user.groups.includes(roles: :permissions)
    summary = Authorization::AccessSummary.new(groups:, environment: Tenancy::Record.current_tenant,
      projects: { @project.identifier => @project.name }, resources: @tables.to_h { |model| [ model.identifier, model.name ] })
    block = summary.blocks.find { |found| found.reach == @project.identifier } || summary.blocks.find { |found| found.reach == "*" }
    block.sentences.map { |sentence| "#{sentence}." }.join(" ") if block&.sentences.present?
  end
end
