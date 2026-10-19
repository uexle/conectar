class Platform::Group < ApplicationRecord
  include Audit::Auditable
  include Authorization::Graph
  include Tenancy::Identifier
  include Formable::Presentable
  include Formable::Queryable

  has_identifier
  protect_identifiers "users", "admins"
  audited store: :platform

  shown_by :id, :name, :identifier
  edited_by :name
  created_with :name

  listed_by columns: %w[id name identifier],
            types: { id: :integer, name: :text, identifier: :text },
            search: %w[name],
            sorts: %w[id name identifier],
            default_sort: "name"

  has_many :platform_users, through: :memberships, source: :platform_user, class_name: "Platform::User"

  # TODO: persist which group new portal users join (admin setting). Identifier is fixed until then.
  DEFAULT_IDENTIFIER = "users"

  scope :restricted, -> { where(restricted: true) }

  normalizes :name, with: ->(value) { value.to_s.strip }
  validates :name, presence: true
  validate :default_group_is_open

  def self.default
    find_by!(identifier: DEFAULT_IDENTIFIER)
  end

  def replace_members!(user_ids, actor:)
    ids = Array(user_ids).map(&:to_i).reject(&:zero?).uniq
    if restricted? && ids.empty?
      errors.add(:base, :last_admin)
      return false
    end
    unless manageable_by?(actor)
      errors.add(:base, :escalation)
      return false
    end
    unless actor.allow?(:platform_users, :read)
      errors.add(:base, :escalation)
      return false
    end
    allowed_ids = Platform::User.pluck(:id)
    allowed_ids |= platform_user_ids
    unless ids.all? { |id| allowed_ids.include?(id) }
      errors.add(:base, :escalation)
      return false
    end

    transaction do
      before = memberships.pluck(:platform_user_id)
      memberships.where.not(platform_user_id: ids).find_each(&:destroy!)
      ids.each do |id|
        next if memberships.exists?(platform_user_id: id)

        if restricted?
          Platform::Membership.grant_restricted!(platform_user: Platform::User.find(id), group: self)
        else
          memberships.create!(platform_user_id: id)
        end
      end
      audit_replacement("group.members_changed", before, ids, actor:, labels: Platform::User.where(id: before | ids).index_by(&:id).transform_values(&:audit_label))
    end
    true
  end

  def replace_roles!(role_ids, actor:)
    ids = Array(role_ids).map(&:to_i).reject(&:zero?).uniq
    roles = Platform::Role.where(id: ids).includes(:permissions).to_a
    if ids.size != roles.size
      errors.add(:base, :invalid_role)
      return false
    end
    if identifier == "admins" && roles.exclude?(Platform::Role.find_by(identifier: "staff"))
      errors.add(:base, :protected_link)
      return false
    end
    if identifier == "users" && roles.exclude?(Platform::Role.find_by(identifier: "member"))
      errors.add(:base, :protected_link)
      return false
    end
    unless restricted?
      if roles.any? { |role| role.permissions.any? { |permission| !Platform::Permission.portal_resource?(permission.resource) } }
        errors.add(:base, :restricted_role)
        return false
      end
    end
    unless roles.all? { |role| role.covered_by?(actor) }
      errors.add(:base, :escalation)
      return false
    end

    transaction do
      before = group_role_ids_snapshot
      group_roles.where.not(role_id: ids).find_each(&:destroy!)
      ids.each { |id| group_roles.find_or_create_by!(role_id: id) }
      audit_replacement("group.roles_changed", before, ids, actor:, labels: Platform::Role.where(id: before | ids).index_by(&:id).transform_values(&:name))
    end
    true
  rescue ActiveRecord::RecordInvalid
    errors.add(:base, :restricted_role)
    false
  end

  def manageable_by?(actor)
    roles.includes(:permissions).all? { |role| role.covered_by?(actor) }
  end

  private
  def group_role_ids_snapshot = group_roles.pluck(:role_id)

  def default_group_is_open
    return unless restricted?
    return unless identifier == DEFAULT_IDENTIFIER

    errors.add(:restricted, :invalid)
  end
end
