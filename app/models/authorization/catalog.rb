# Tenant permission dimensions for the role editor and Permission validation.
#
# After published models exist, append their identifiers in +resources+ without
# changing the role permissions view — it already iterates this catalog.
class Authorization::Catalog
  FIXED_RESOURCES = %w[ * schema projects access api ].freeze

  def self.resources
    FIXED_RESOURCES
    # + published_model_identifiers
  end

  def self.projects
    [ "*" ] + Organizations::Project.order(:identifier).pluck(:identifier)
  end

  def self.actions
    Authorization::Checker::ACTIONS.keys
  end

  def self.scopes
    Organizations::Permission::SCOPES
  end

  def self.ui_actions
    %w[ read create update delete ]
  end

  def projects = self.class.projects
  def resources = self.class.resources
  def actions = self.class.actions
  def scopes = self.class.scopes
  def ui_actions = self.class.ui_actions
end
