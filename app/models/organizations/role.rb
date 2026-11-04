class Organizations::Role < Tenancy::Record
  include Audit::Auditable
  include Authorization::RoleGrant
  include Formable::Presentable
  include Formable::Queryable

  has_identifier
  protect_identifiers "owner", "member"

  PERMISSION_KEYS = %i[ project resource action scope ].freeze

  shown_by :id, :name, :identifier
  edited_by :name
  created_with :name

  listed_by columns: %w[id name identifier],
            types: { id: :integer, name: :text, identifier: :text },
            search: %w[name],
            sorts: %w[id name identifier],
            default_sort: "name"

  has_many :group_roles, dependent: :destroy, inverse_of: :role
  has_many :groups, through: :group_roles
  has_many :permissions, dependent: :destroy, inverse_of: :role

  audited trail: Organizations::AuditEvent

  normalizes :name, with: ->(value) { value.to_s.strip }
  validates :name, presence: true

  def self.visible_to(user, action:)
    return none unless user.allow?(:roles, action, scope: :own)

    if user.allow?(:roles, action, scope: :all)
      all
    else
      joins(group_roles: { group: :memberships })
        .where(memberships: { organizations_user_id: user.id })
        .distinct
    end
  end

  def self.permission_catalog = Authorization::Catalog

  # One cell per project and resource; any `all` row widens the cell.
  def self.permission_matrix_cell(matrix, tuple)
    cell = matrix[[ tuple[:project], tuple[:resource] ]] ||= { actions: [], scope: tuple[:scope] }
    cell[:scope] = "all" if tuple[:scope] == "all"
    cell
  end

  def replace_permissions!(tuples, actor:)
    unless covered_by?(actor)
      errors.add(:base, :escalation)
      return false
    end

    super
  end

  private
  def grant_context(tuple)
    { project: tuple[:project], scope: tuple[:scope] }
  end

  # `recurso:ação`, com o projeto e o escopo só quando fogem do padrão (`*` e `all`).
  def audit_permission(attributes)
    label = "#{attributes[:resource]}:#{attributes[:action]}"
    label += " [#{attributes[:project]}]" unless attributes[:project] == "*"
    label += " (#{attributes[:scope]})" unless attributes[:scope] == "all"
    label
  end
end
