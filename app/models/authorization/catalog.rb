# Tenant permission dimensions for the role editor and Permission validation.
#
# After published models exist, append their identifiers in +resources+ without
# changing the role permissions view — it already iterates this catalog.
class Authorization::Catalog
  FIXED_RESOURCES = %w[ * schema projects access api ].freeze
  UI_ACTIONS = %w[ read create update delete ].freeze

  def self.resources
    FIXED_RESOURCES
    # + published_model_identifiers
  end

  def self.projects
    [ "*" ] + Organizations::Project.order(:name).pluck(:identifier)
  end

  def self.project_sections
    names = Organizations::Project.order(:name).pluck(:identifier, :name).to_h
    projects.map do |id|
      {
        id:,
        label: id == "*" ? I18n.t("tenant_roles.general") : names.fetch(id, id)
      }
    end
  end

  def self.actions = Authorization::Checker::ACTIONS.keys
  def self.scopes = Organizations::Permission::SCOPES
  def self.ui_actions = UI_ACTIONS

  def self.valid_tuple?(tuple)
    resources.include?(tuple[:resource]) &&
      projects.include?(tuple[:project]) &&
      actions.include?(tuple[:action]) &&
      scopes.include?(tuple[:scope])
  end
end
