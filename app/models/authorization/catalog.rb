# Tenant permission dimensions for the role editor and Permission validation.
#
# Tenant-wide resources live only under project "*". Product resources live under
# a project id (or "*" for all projects). Published model identifiers are appended
# in +project_resources+ — the role editor already iterates +sections+.
class Authorization::Catalog
  TENANT_RESOURCES = %w[ * users groups roles projects api emails audit settings ].freeze
  PROJECT_RESOURCES = %w[ * schema ].freeze
  UI_ACTIONS = %w[ read create update delete ].freeze
  # Tenant-wide resources whose `own` scope means something (people, groups, roles of the actor's
  # groups); on the others the role editors save `all`.
  SCOPED_RESOURCES = %w[ users groups roles ].freeze
  # Resources with fewer actions than the full set: the role editors offer only these and a
  # permission with another action is invalid. The email log and the audit trail are only read;
  # `api` is the API gate (ADR 0007); settings are declared in code, so they are read and updated.
  LIMITED_ACTIONS = {
    "emails" => %w[ read ],
    "audit" => %w[ read ],
    "api" => %w[ read ],
    "settings" => %w[ read update ]
  }.freeze

  # Tenant-wide resources (no project id). Excludes "*" — that covers product too.
  def self.tenant_wide_resources
    TENANT_RESOURCES - [ "*" ]
  end

  def self.resources
    (TENANT_RESOURCES + PROJECT_RESOURCES).uniq
  end

  def self.projects
    [ "*" ] + project_identifiers
  end

  def self.project_identifiers
    Organizations::Project.order(:name).pluck(:identifier)
  end

  def self.tenant_resources = TENANT_RESOURCES

  def self.project_resources(project_id = nil)
    PROJECT_RESOURCES + published_model_identifiers_for(project_id)
  end

  def self.published_model_identifiers_for(project_id)
    return [] if project_id.blank? || project_id == "*"

    Organizations::Model.published_identifiers(project_identifier: project_id)
  end

  def self.sections
    names = Organizations::Project.order(:name).pluck(:identifier, :name).to_h
    [
      {
        id: "*",
        label: I18n.t("permission_matrix.general"),
        kind: :tenant,
        resources: tenant_resources
      },
      *project_identifiers.map do |id|
        {
          id:,
          label: names.fetch(id, id),
          kind: :project,
          resources: project_resources(id)
        }
      end
    ]
  end

  def self.actions = Authorization::Checker::ACTIONS.keys
  def self.scopes = Organizations::Permission::SCOPES
  def self.ui_actions = UI_ACTIONS

  def self.ui_actions_for(resource)
    LIMITED_ACTIONS.fetch(resource.to_s, UI_ACTIONS)
  end

  def self.action_allowed?(resource, action)
    limited = LIMITED_ACTIONS[resource.to_s]
    limited.nil? || limited.include?(action.to_s)
  end

  def self.valid_tuple?(tuple)
    project = tuple[:project].to_s
    resource = tuple[:resource].to_s

    return false unless actions.include?(tuple[:action].to_s)
    return false unless action_allowed?(resource, tuple[:action])
    return false unless scopes.include?(tuple[:scope].to_s)
    return false unless projects.include?(project)

    case resource
    when *tenant_wide_resources
      project == "*"
    when "*"
      true
    when "schema"
      true
    else
      published_model_resource?(project, resource)
    end
  end

  def self.published_model_resource?(project, resource)
    Organizations::Model.published_identifiers(project_identifier: project == "*" ? nil : project).include?(resource)
  end
end
