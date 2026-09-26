class Organizations::Group < Tenancy::Record
  include Authorization::Graph
  include Authorization::Shield
  include Formable::Presentable
  include Formable::Queryable

  PROTECTED_IDENTIFIERS = %w[owners members].freeze
  DEFAULT_IDENTIFIER = "members"

  shown_by :id, :identifier
  edited_by :identifier
  created_with :identifier

  listed_by columns: %w[id identifier],
            search: %w[identifier],
            sorts: %w[id identifier],
            default_sort: "identifier"

  has_many :organizations_users, through: :memberships, source: :organizations_user,
           class_name: "Organizations::User"

  validates :identifier, presence: true, uniqueness: true
  normalizes :identifier, with: ->(value) { value.to_s.strip }

  def self.default
    find_by!(identifier: DEFAULT_IDENTIFIER)
  end

  def replace_members!(user_ids)
    ids = Array(user_ids).map(&:to_i).reject(&:zero?).uniq
    if last_owner_removal?(ids)
      errors.add(:base, :last_owner)
      return false
    end

    transaction do
      memberships.where.not(organizations_user_id: ids).find_each(&:destroy!)
      ids.each { |id| memberships.find_or_create_by!(organizations_user_id: id) }
    end
    true
  end

  def replace_roles!(role_ids, actor:)
    ids = Array(role_ids).map(&:to_i).reject(&:zero?).uniq
    roles = Organizations::Role.where(id: ids).to_a
    if ids.size != roles.size
      errors.add(:base, :invalid_role)
      return false
    end
    if seed_owner_role_removal?(roles)
      errors.add(:base, :protected_link)
      return false
    end
    unless roles.all? { |role| role.covered_by?(actor) }
      errors.add(:base, :escalation)
      return false
    end

    transaction do
      group_roles.where.not(role_id: ids).find_each(&:destroy!)
      ids.each { |id| group_roles.find_or_create_by!(role_id: id) }
    end
    true
  end

  private
  def last_owner_removal?(user_ids)
    identifier == "owners" && user_ids.empty?
  end

  def seed_owner_role_removal?(roles)
    return false unless identifier == "owners"

    owner = Organizations::Role.find_by(identifier: "owner")
    owner && roles.exclude?(owner)
  end
end
