# Closed permission catalog for the control plane (no projects or scopes).
#
# Same +sections+ shape as Authorization::Catalog so the shared role-permissions
# partial can render both planes.
class Platform::Catalog
  UI_ACTIONS = %w[ read create update delete ].freeze

  def self.resources
    Platform::Permission::RESOURCES
  end

  def self.sections
    [
      {
        id: "*",
        label: I18n.t("permission_matrix.general"),
        kind: :platform,
        resources: resources
      }
    ]
  end

  def self.actions = Authorization::Checker::ACTIONS.keys
  def self.ui_actions = UI_ACTIONS
  def self.ui_actions_for(resource) = Authorization::Catalog.ui_actions_for(resource)
  def self.scopes = [].freeze

  def self.valid_tuple?(tuple)
    actions.include?(tuple[:action].to_s) && resources.include?(tuple[:resource].to_s) &&
      Authorization::Catalog.action_allowed?(tuple[:resource], tuple[:action])
  end
end
