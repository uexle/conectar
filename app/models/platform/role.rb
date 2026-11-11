class Platform::Role < ApplicationRecord
  include Audit::Auditable
  include Authorization::RoleGrant
  include Tenancy::Identifier
  include Formable::Queryable

  has_identifier
  protect_identifiers "member", "staff"
  audited trail: Platform::AuditEvent

  PERMISSION_KEYS = %i[ resource action ].freeze

  queried_by types: { id: :integer, name: :text, identifier: :text },
             search: %w[name],
             sorts: %w[id name identifier],
             default_sort: "name"

  has_many :group_roles, dependent: :destroy, inverse_of: :role
  has_many :groups, through: :group_roles
  has_many :permissions, dependent: :destroy, inverse_of: :role

  normalizes :name, with: ->(value) { value.to_s.strip }
  validates :name, presence: true

  def self.permission_catalog = Platform::Catalog

  # The control plane has no projects: one cell per resource.
  def self.permission_matrix_cell(matrix, tuple)
    matrix[[ "*", tuple[:resource] ]] ||= { actions: [] }
  end

  private
  def grant_context(_tuple) = {}

  def audit_permission(attributes)
    "#{attributes[:resource]}:#{attributes[:action]}"
  end
end
