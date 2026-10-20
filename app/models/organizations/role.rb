class Organizations::Role < Tenancy::Record
  include Audit::Auditable
  include Formable::Presentable
  include Formable::Queryable

  has_identifier
  protect_identifiers "owner", "member"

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
    unless covered_by?(actor)
      errors.add(:base, :escalation)
      return false
    end

    normalized = normalize_permission_tuples(tuples)
    return false unless permissions_grantable?(normalized, actor)

    transaction do
      before = permissions.map { |permission| audit_permission(permission.attributes.symbolize_keys) }
      permissions.destroy_all
      normalized.each { |tuple| permissions.create!(tuple) }
      audit_replacement("role.permissions_replaced", before, normalized.map { |tuple| audit_permission(tuple) }, actor:)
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

  def active_permission_sections
    matrix = permission_matrix
    Authorization::Catalog.sections.filter_map do |section|
      rows = section.fetch(:resources).filter_map do |resource|
        cell = matrix[[ section.fetch(:id), resource ]]
        next unless cell && cell[:actions].any?

        { resource:, actions: cell[:actions], scope: cell[:scope] }
      end
      next if rows.empty?

      section.merge(rows:)
    end
  end

  private
  # `recurso:ação`, com o projeto e o escopo só quando fogem do padrão (`*` e `all`).
  def audit_permission(attributes)
    label = "#{attributes[:resource]}:#{attributes[:action]}"
    label += " [#{attributes[:project]}]" unless attributes[:project] == "*"
    label += " (#{attributes[:scope]})" unless attributes[:scope] == "all"
    label
  end

  def normalize_permission_tuples(tuples)
    Array(tuples).filter_map do |tuple|
      attrs = tuple.to_h.symbolize_keys.slice(:project, :resource, :action, :scope)
      next if attrs.values.any?(&:blank?)

      attrs.transform_values!(&:to_s)
    end.uniq
  end

  def permissions_grantable?(tuples, actor)
    tuples.each do |tuple|
      unless Authorization::Catalog.valid_tuple?(tuple)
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
