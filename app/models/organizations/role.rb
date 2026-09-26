class Organizations::Role < Tenancy::Record
  include Authorization::Shield
  include Formable::Presentable
  include Formable::Queryable

  PROTECTED_IDENTIFIERS = %w[owner member].freeze

  shown_by :id, :identifier
  edited_by :identifier
  created_with :identifier

  listed_by columns: %w[id identifier],
            search: %w[identifier],
            sorts: %w[id identifier],
            default_sort: "identifier"

  has_many :group_roles, dependent: :destroy, inverse_of: :role
  has_many :groups, through: :group_roles
  has_many :permissions, dependent: :destroy, inverse_of: :role

  validates :identifier, presence: true, uniqueness: true
  normalizes :identifier, with: ->(value) { value.to_s.strip }

  def covered_by?(actor)
    permissions.all? do |permission|
      actor.allow?(
        permission.resource,
        permission.action,
        project: permission.project,
        scope: permission.scope
      )
    end
  end

  def replace_permissions!(tuples, actor:)
    normalized = normalize_permission_tuples(tuples)
    return false unless permissions_grantable?(normalized, actor)

    transaction do
      permissions.destroy_all
      normalized.each { |tuple| permissions.create!(tuple) }
    end
    true
  rescue ActiveRecord::RecordInvalid => error
    errors.merge!(error.record.errors)
    false
  end

  def permission_matrix
    permissions.each_with_object({}) do |permission, matrix|
      key = [ permission.project, permission.resource ]
      matrix[key] ||= { actions: [], scope: permission.scope }
      matrix[key][:actions].concat(Authorization::Checker::ACTIONS.fetch(permission.action, []))
      matrix[key][:actions].uniq!
      matrix[key][:scope] = "all" if permission.scope == "all"
    end
  end

  private
  def normalize_permission_tuples(tuples)
    Array(tuples).filter_map do |tuple|
      attrs = tuple.to_h.symbolize_keys.slice(:project, :resource, :action, :scope)
      next if attrs.values.any?(&:blank?)

      attrs.transform_values!(&:to_s)
    end.uniq
  end

  def permissions_grantable?(tuples, actor)
    tuples.each do |tuple|
      unless Authorization::Catalog.resources.include?(tuple[:resource])
        errors.add(:base, :invalid_permission)
        return false
      end
      unless Authorization::Catalog.projects.include?(tuple[:project])
        errors.add(:base, :invalid_permission)
        return false
      end
      unless Authorization::Catalog.actions.include?(tuple[:action])
        errors.add(:base, :invalid_permission)
        return false
      end
      unless Authorization::Catalog.scopes.include?(tuple[:scope])
        errors.add(:base, :invalid_permission)
        return false
      end
      unless actor.allow?(tuple[:resource], tuple[:action], project: tuple[:project], scope: tuple[:scope])
        errors.add(:base, :escalation)
        return false
      end
    end
    true
  end
end
