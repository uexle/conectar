module Authorization::RoleGrant
  extend ActiveSupport::Concern

  class_methods do
    # Rows of the permission screen keyed by [section, resource]. Takes Permission rows or the
    # tuples read from the form, so a refused save shows what was sent.
    def permission_matrix_for(tuples)
      tuples.each_with_object({}) do |tuple, matrix|
        cell = permission_matrix_cell(matrix, tuple)
        cell[:actions].concat(Authorization::Checker::ACTIONS.fetch(tuple[:action], []))
        cell[:actions].uniq!
      end
    end
  end

  def covered_by?(actor)
    permissions.all? do |permission|
      actor.allow?(permission.resource, permission.action, **grant_context(permission))
    end
  end

  def replace_permissions!(tuples, actor:)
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
    self.class.permission_matrix_for(permissions)
  end

  def active_permission_sections
    matrix = permission_matrix
    self.class.permission_catalog.sections.filter_map do |section|
      rows = section.fetch(:resources).filter_map do |resource|
        cell = matrix[[ section.fetch(:id), resource ]]
        next unless cell && cell[:actions].any?

        { resource: }.merge(cell)
      end
      next if rows.empty?

      section.merge(rows:)
    end
  end

  private
  def normalize_permission_tuples(tuples)
    Array(tuples).filter_map do |tuple|
      attrs = tuple.to_h.symbolize_keys.slice(*self.class::PERMISSION_KEYS)
      next if attrs.values.any?(&:blank?)

      attrs.transform_values!(&:to_s)
    end.uniq
  end

  def permissions_grantable?(tuples, actor)
    tuples.each do |tuple|
      unless self.class.permission_catalog.valid_tuple?(tuple)
        errors.add(:base, :invalid_permission)
        return false
      end
      unless actor.allow?(tuple[:resource], tuple[:action], **grant_context(tuple))
        errors.add(:base, :escalation)
        return false
      end
    end
    true
  end
end
