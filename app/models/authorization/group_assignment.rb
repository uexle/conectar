module Authorization::GroupAssignment
  extend ActiveSupport::Concern

  class_methods do
    def default
      find_by!(identifier: self::DEFAULT_IDENTIFIER)
    end
  end

  def replace_members!(user_ids, actor:)
    ids = Array(user_ids).map(&:to_i).reject(&:zero?).uniq
    if ids.empty? && (error = last_member_error)
      errors.add(:base, error)
      return false
    end
    unless manageable_by?(actor)
      errors.add(:base, :escalation)
      return false
    end
    allowed_ids = assignable_user_ids(actor)
    unless allowed_ids && ids.all? { |id| allowed_ids.include?(id) }
      errors.add(:base, :escalation)
      return false
    end

    transaction do
      before = memberships.pluck(member_key)
      memberships.where.not(member_key => ids).find_each(&:destroy!)
      ids.each { |id| add_member!(id) }
      audit_replacement("group.members_changed", before, ids, actor:, labels: user_class.where(id: before | ids).index_by(&:id).transform_values(&:audit_label))
    end
    true
  end

  # A person just created joins the group, with the same rule (the actor covers the group's roles)
  # and the same audit event as replace_members!. Not through it: a new account belongs to no group
  # yet, so an actor who reads only their own groups' people would not see it there.
  def admit!(user, actor:)
    unless manageable_by?(actor)
      errors.add(:base, :escalation)
      return false
    end

    transaction do
      add_member!(user.id)
      audit_replacement("group.members_changed", [], [ user.id ], actor:, labels: { user.id => user.audit_label })
    end
    true
  end

  def replace_roles!(role_ids, actor:)
    ids = Array(role_ids).map(&:to_i).reject(&:zero?).uniq
    roles = role_class.where(id: ids).includes(:permissions).to_a
    if ids.size != roles.size
      errors.add(:base, :invalid_role)
      return false
    end
    if (required = self.class::PROTECTED_ROLES[identifier]) && roles.exclude?(role_class.find_by(identifier: required))
      errors.add(:base, :protected_link)
      return false
    end
    return false unless assignable_roles?(roles, ids, actor)
    unless roles.all? { |role| role.covered_by?(actor) }
      errors.add(:base, :escalation)
      return false
    end

    transaction do
      before = group_roles.pluck(:role_id)
      group_roles.where.not(role_id: ids).find_each(&:destroy!)
      ids.each { |id| group_roles.find_or_create_by!(role_id: id) }
      audit_replacement("group.roles_changed", before, ids, actor:, labels: role_class.where(id: before | ids).index_by(&:id).transform_values(&:name))
    end
    true
  end

  # The actor covers every role of the group. Roles loaded with their permissions are read as they are.
  def manageable_by?(actor)
    (roles.loaded? ? roles : roles.includes(:permissions)).all? { |role| role.covered_by?(actor) }
  end
end
