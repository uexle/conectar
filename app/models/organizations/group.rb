class Organizations::Group < Tenancy::Record
  include Audit::Auditable
  include Authorization::Graph
  include Formable::Presentable
  include Formable::Queryable

  has_identifier
  protect_identifiers "owners", "members"
  DEFAULT_IDENTIFIER = "members"

  shown_by :id, :name, :identifier
  edited_by :name
  created_with :name

  listed_by columns: %w[id name identifier],
            types: { id: :integer, name: :text, identifier: :text },
            search: %w[name],
            sorts: %w[id name identifier],
            default_sort: "name"

  has_many :organizations_users, through: :memberships, source: :organizations_user,
           class_name: "Organizations::User"

  audited trail: Organizations::AuditEvent

  normalizes :name, with: ->(value) { value.to_s.strip }
  validates :name, presence: true

  def self.default
    find_by!(identifier: DEFAULT_IDENTIFIER)
  end

  def self.visible_to(user, action:)
    return none unless user.allow?(:groups, action, scope: :own)

    if user.allow?(:groups, action, scope: :all)
      all
    else
      joins(:memberships).where(memberships: { organizations_user_id: user.id }).distinct
    end
  end

  def replace_members!(user_ids, actor:)
    ids = Array(user_ids).map(&:to_i).reject(&:zero?).uniq
    if identifier == "owners" && ids.empty?
      errors.add(:base, :last_owner)
      return false
    end
    unless manageable_by?(actor)
      errors.add(:base, :escalation)
      return false
    end
    allowed_ids = Organizations::User.visible_to(actor, action: :read).pluck(:id)
    allowed_ids |= organizations_user_ids
    unless ids.all? { |id| allowed_ids.include?(id) }
      errors.add(:base, :escalation)
      return false
    end

    transaction do
      before = memberships.pluck(:organizations_user_id)
      memberships.where.not(organizations_user_id: ids).find_each(&:destroy!)
      ids.each { |id| memberships.find_or_create_by!(organizations_user_id: id) }
      audit_replacement("group.members_changed", before, ids, actor:, labels: Organizations::User.where(id: before | ids).index_by(&:id).transform_values(&:audit_label))
    end
    true
  end

  def replace_roles!(role_ids, actor:)
    ids = Array(role_ids).map(&:to_i).reject(&:zero?).uniq
    roles = Organizations::Role.where(id: ids).includes(:permissions).to_a
    if ids.size != roles.size
      errors.add(:base, :invalid_role)
      return false
    end
    if identifier == "owners" && roles.exclude?(Organizations::Role.find_by(identifier: "owner"))
      errors.add(:base, :protected_link)
      return false
    end
    allowed_ids = Organizations::Role.visible_to(actor, action: :read).pluck(:id)
    allowed_ids |= self.role_ids
    unless ids.all? { |id| allowed_ids.include?(id) } && roles.all? { |role| role.covered_by?(actor) }
      errors.add(:base, :escalation)
      return false
    end

    transaction do
      before = group_roles.pluck(:role_id)
      group_roles.where.not(role_id: ids).find_each(&:destroy!)
      ids.each { |id| group_roles.find_or_create_by!(role_id: id) }
      audit_replacement("group.roles_changed", before, ids, actor:, labels: Organizations::Role.where(id: before | ids).index_by(&:id).transform_values(&:name))
    end
    true
  end

  def manageable_by?(actor)
    roles.includes(:permissions).all? { |role| role.covered_by?(actor) }
  end
end
