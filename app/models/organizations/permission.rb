class Organizations::Permission < Tenancy::Record
  RESOURCES = %w[ * schema projects access api ].freeze
  SCOPES = %w[ own all ].freeze

  belongs_to :role, inverse_of: :permissions

  validates :project, :resource, :scope, presence: true
  validates :resource, inclusion: { in: RESOURCES }
  validates :action, presence: true, inclusion: { in: Authorization::Checker::ACTIONS.keys }
  validates :scope, inclusion: { in: SCOPES }
end
