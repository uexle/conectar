# The environment's home (`/`): what needs the person, where she continues and what changed, in
# blocks composed by her permissions. A block she has no permission for is neither drawn nor read.
# Everything here is read from what already exists; nothing is stored but two host-only cookies
# (`recent_nav`, and the dismissed first steps, written by the browser).
class Tenant::HomesController < TenantController
  FIRST_STEPS_COOKIE = "first_steps_dismissed"
  RETURN_AFTER = 3.days
  SINCE_LIMIT = 4
  ACTIVITY_LIMIT = 8
  TEAM_AVATARS = 5
  NEVER_NAMES = 3
  # The areas besides the projects; reading none of them in full (every member reads her own groups),
  # and no project, is having no access.
  AREAS = %w[ projects users groups roles emails audit settings ].freeze

  helper_method :activity_people, :activity_models

  def show
    @organization = Platform::Organization.find_by!(slug: Tenancy::Record.current_tenant)
    @projects = accessible_projects.to_a
    if @projects.empty? && AREAS.none? { |area| allow?(area, scope: :all) }
      @owners = owners
      return render :no_access
    end

    @plan = Organizations::PlanUsage.new(@organization.slug)
    @attention = Organizations::Attention.new(current_tenant_user, plan: @plan).items
    load_tables
    load_since
    load_first_steps
    @welcome = welcome_sentence if current_tenant_user.first_session?(Current.session)
    @recents = recent_nav_items
    load_project_cards if @projects.size > 1 || (@projects.empty? && allow?(:projects))
    load_single_drafts if @projects.one?
    @plan_shown = allow?(:settings)
    load_team if allow?(:users)
    load_activity if allow?(:audit)
    @owners = owners
  end

  private
  def allow?(resource, action = :read, **context) = current_tenant_user.allow?(resource, action, **context)

  # Every published table she reads in the visible projects, with its count, last change and, back
  # after RETURN_AFTER, the records created or edited since her previous visit: one query for all.
  def load_tables
    models = Organizations::Model.live.catalog.where.not(physical_table_name: [ nil, "" ])
      .where(project_id: @projects.map(&:id)).includes(:project).order(:name).to_a
    @previous_visit = current_tenant_user.previous_visit_at(Current.session)
    since = @previous_visit if @previous_visit && @previous_visit < RETURN_AFTER.ago
    rows = Organizations::Model::Entry.rows_across(current_tenant_user, models) do |model, scope|
      changed = since ? ActiveRecord::Base.sanitize_sql_array([ "SUM(updated_at > ?)", since ]) : "0"
      scope.unscope(:order).select(Arel.sql(model.id.to_s), Arel.sql("COUNT(*)"), Arel.sql("MAX(updated_at)"), Arel.sql(changed))
    end
    time = ActiveRecord::Type.lookup(:datetime)
    @table_stats = rows.to_h { |id, count, at, changed| [ id, { count:, at: time.deserialize(at), changed: changed.to_i } ] }
    @tables = models.select { |model| @table_stats.key?(model.id) }
    @since = since
  end

  def load_since
    return unless @since

    @since_tables = @tables.select { |model| @table_stats.dig(model.id, :changed).positive? }
      .sort_by { |model| -@table_stats.dig(model.id, :changed) }.first(SINCE_LIMIT)
  end

  def load_first_steps
    return if cookies[FIRST_STEPS_COOKIE].present?
    return unless allow?(:projects) || current_tenant_user.permitted_project_identifiers(resource: "schema", action: "read").present?

    steps = Organizations::FirstSteps.new
    @first_steps = steps unless steps.complete?
  end

  # What the person may do, in the sentences of her sheet (D3): the first reach she has.
  def welcome_sentence
    groups = current_tenant_user.groups.includes(roles: :permissions)
    summary = Authorization::AccessSummary.new(groups:, environment: @organization.name,
      projects: @projects.to_h { |project| [ project.identifier, project.name ] }, resources: @tables.to_h { |model| [ model.identifier, model.name ] })
    block = summary.blocks.first
    block && "#{block.label}: #{block.sentences.join(", ")}"
  end

  # The cards of the projects: her readable tables, drafts with `schema` there, and the last change
  # (from the Activity she reads, with who made it; otherwise when her tables last changed).
  def load_project_cards
    ids = @projects.map(&:id)
    @project_cards = true
    @drafts = drafts_by_project(@projects)
    @latest_change = {}
    return unless allow?(:audit)

    visible = visible_activity
    latest = visible.where(category: "record", project_id: ids).group(:project_id).maximum(:id)
    events = latest.any? ? visible.where(id: latest.values).to_a : []
    people = helpers.record_history_people(events)
    @latest_change = events.to_h { |event| [ event.project_id, { at: event.created_at, name: people[event.actor_id] } ] }
  end

  def load_single_drafts
    @single_drafts = drafts_by_project(@projects).values.sum
  end

  # Drafts per project, only where she has `schema`.
  def drafts_by_project(projects)
    schema = projects.select { |project| allow?(:schema, project: project.identifier) }.map(&:id)
    schema.any? ? Organizations::Model.catalog.where(publication_status: "draft", project_id: schema).group(:project_id).count : {}
  end

  def load_team
    people = Organizations::User.visible_to(current_tenant_user, action: :read)
    @team = {
      count: people.count,
      names: people.order(:first_name, :last_name).limit(TEAM_AVATARS).map(&:name),
      groups: (Organizations::Group.visible_to(current_tenant_user, action: :read).count if allow?(:groups)),
      never_count: people.never_signed_in.count,
      never_names: people.never_signed_in.order(:first_name, :last_name).limit(NEVER_NAMES).map(&:name),
      creatable: allow?(:users, :create) && !Organizations::User.plan_limit_reached?
    }
  end

  def load_activity
    @activity = visible_activity.order(created_at: :desc, id: :desc).limit(ACTIVITY_LIMIT).to_a
  end

  # The Activity she reads (`audit:read`; records by her read scope), built once for the page.
  def visible_activity
    @visible_activity ||= Organizations::AuditEvent.visible_to(current_tenant_user)
  end

  def owners
    Organizations::Group.find_by(identifier: "owners")&.organizations_users&.order(:first_name, :last_name)&.to_a || []
  end

  # The names the Activity's sentences need, for the events of the page only (as in the Activity).
  def activity_people
    @activity_people ||= helpers.record_history_people((@activity || []).select { |event| event.category == "record" })
  end

  def activity_models
    @activity_models ||= Organizations::Model.joins(:project).where(id: (@activity || []).filter_map(&:model_id).uniq)
      .pluck("organizations_models.id", "organizations_models.name", "organizations_projects.id", "organizations_projects.name")
      .to_h { |id, name, project_id, project| [ id, { name:, project_id:, project: } ] }
  end
end
