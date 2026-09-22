class Organizations::Role < Tenancy::Record
  include Authorization::Shield
  include Forms::Modal
  include Listings::Queryable
  include Shows::Presentable

  PROTECTED_IDENTIFIERS = %w[owner member].freeze

  created_from_modal :identifier
  listed_by columns: %w[identifier], search: %w[identifier], sorts: %w[identifier], default_sort: "identifier"
  shown_by :identifier

  has_many :group_roles, dependent: :destroy, inverse_of: :role
  has_many :groups, through: :group_roles
  has_many :permissions, dependent: :destroy, inverse_of: :role

  validates :identifier, presence: true, uniqueness: true
end
