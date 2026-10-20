class Platform::Role < ApplicationRecord
  include Audit::Auditable
  include Tenancy::Identifier
  include Formable::Presentable
  include Formable::Queryable

  has_identifier
  protect_identifiers "member", "staff"
  audited trail: Platform::AuditEvent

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

  normalizes :name, with: ->(value) { value.to_s.strip }
  validates :name, presence: true

  def covered_by?(actor)
    permissions.all? do |permission|
      actor.allow?(permission.resource, permission.action)
    end
  end

  def replace_permissions!(tuples, actor:)
    normalized = normalize_permission_tuples(tuples)
    return false unless permissions_grantable?(normalized, actor)

    transaction do
      before = permissions.map { |permission| "#{permission.resource}:#{permission.action}" }
      permissions.destroy_all
      normalized.each { |tuple| permissions.create!(tuple) }
      after = normalized.map { |tuple| "#{tuple[:resource]}:#{tuple[:action]}" }
      audit_replacement("role.permissions_replaced", before, after, actor:)
    end
    true
  rescue ActiveRecord::RecordInvalid => error
    errors.merge!(error.record.errors)
    false
  end

  def permission_matrix
    permissions.each_with_object({}) do |permission, matrix|
      key = [ "*", permission.resource ]
      matrix[key] ||= { actions: [] }
      matrix[key][:actions].concat(Authorization::Checker::ACTIONS.fetch(permission.action, []))
      matrix[key][:actions].uniq!
    end
  end

  def active_permission_sections
    matrix = permission_matrix
    Platform::Catalog.sections.filter_map do |section|
      rows = section.fetch(:resources).filter_map do |resource|
        cell = matrix[[ section.fetch(:id), resource ]]
        next unless cell && cell[:actions].any?

        { resource:, actions: cell[:actions] }
      end
      next if rows.empty?

      section.merge(rows:)
    end
  end

  private
  def normalize_permission_tuples(tuples)
    Array(tuples).filter_map do |tuple|
      attrs = tuple.to_h.symbolize_keys.slice(:resource, :action)
      next if attrs.values.any?(&:blank?)

      attrs.transform_values!(&:to_s)
    end.uniq
  end

  def permissions_grantable?(tuples, actor)
    tuples.each do |tuple|
      unless Platform::Catalog.valid_tuple?(tuple)
        errors.add(:base, :invalid_permission)
        return false
      end
      unless actor.allow?(tuple[:resource], tuple[:action])
        errors.add(:base, :escalation)
        return false
      end
    end
    true
  end
end
