class Organizations::Permission < Tenancy::Record
  RESOURCES = Authorization::Catalog.resources
  SCOPES = %w[ own all ].freeze

  belongs_to :role, inverse_of: :permissions

  validates :project, :resource, :scope, presence: true
  validates :action, presence: true, inclusion: { in: Authorization::Checker::ACTIONS.keys }
  validates :scope, inclusion: { in: SCOPES }
  validate :tuple_in_catalog

  private
  def tuple_in_catalog
    return if Authorization::Catalog.valid_tuple?(project:, resource:, action:, scope:)

    errors.add(:resource, :inclusion)
  end
end
