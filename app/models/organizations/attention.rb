# What asks for the person's action on the environment's home, in this order and at most LIMIT: a
# publication that failed (`schema` in its project), e-mails that failed in the last 24 hours
# (`emails:read`), people added more than 7 days ago who never came in (`users:read`, only the ones
# she sees) and the Test plan at 80 % or more of a ceiling (`settings`). Each kind is read only when
# she has its permission. The caller turns each item into a sentence and a destination.
#
# Of a project (`project:`), with `schema` in it: its failed publications, then its drafts not yet
# published (one item, the latest as `subject`). Nothing of the environment.
class Organizations::Attention
  LIMIT = 4
  EMAILS_WINDOW = 24.hours
  NEVER_SIGNED_IN_AFTER = 7.days

  # `subject`: the failed models (with `project`), the people who never came in, the plan rows near
  # the ceiling; `count` how many there are; `at` when it happened, when that says something.
  Item = Data.define(:kind, :tone, :count, :subject, :at)

  def initialize(user, plan: nil, project: nil, now: Time.current)
    @user = user
    @plan = plan
    @project = project
    @now = now
  end

  def items
    @items ||= (@project ? project_items : environment_items).compact.first(LIMIT)
  end

  private
  def environment_items = [ *publication_failures, failed_emails, never_signed_in, plan_limit ]

  def project_items
    return [] unless @user.allow?(:schema, :read, project: @project.identifier)

    [ *publication_failures, drafts ]
  end

  def publication_failures
    models = Organizations::Model.catalog.where(publication_status: "error").includes(:project).order(updated_at: :desc)
    if @project
      models = models.where(project_id: @project.id)
    else
      projects = @user.permitted_project_identifiers(resource: "schema", action: "read")
      return [] if projects.blank?

      models = models.where(organizations_projects: { identifier: projects }).references(:project) unless projects == :all
    end
    models.limit(LIMIT).map { |model| Item.new(kind: :publication, tone: :danger, count: 1, subject: model, at: model.updated_at) }
  end

  def drafts
    models = Organizations::Model.catalog.where(project_id: @project.id, publication_status: "draft")
    latest = models.order(updated_at: :desc, id: :desc).first
    Item.new(kind: :drafts, tone: :neutral, count: models.count, subject: latest, at: latest.updated_at) if latest
  end

  def failed_emails
    return unless @user.allow?(:emails, :read)

    count = Organizations::MailDelivery.where(status: "failed", created_at: (@now - EMAILS_WINDOW)..).count
    Item.new(kind: :emails, tone: :warning, count:, subject: nil, at: nil) if count.positive?
  end

  def never_signed_in
    return unless @user.allow?(:users, :read)

    people = Organizations::User.visible_to(@user, action: :read).never_signed_in
      .where(created_at: ...(@now - NEVER_SIGNED_IN_AFTER)).order(:first_name, :last_name).to_a
    Item.new(kind: :never_signed_in, tone: :neutral, count: people.size, subject: people, at: nil) if people.any?
  end

  def plan_limit
    return unless @plan && @user.allow?(:settings, :read)

    rows = @plan.near_limit
    Item.new(kind: :plan, tone: :warning, count: rows.size, subject: rows, at: nil) if rows.any?
  end
end
