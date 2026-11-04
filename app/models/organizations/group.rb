class Organizations::Group < Tenancy::Record
  include Audit::Auditable
  include Authorization::GroupAssignment
  include Authorization::Graph
  include Formable::Presentable
  include Formable::Queryable

  has_identifier
  protect_identifiers "owners", "members"
  DEFAULT_IDENTIFIER = "members"
  PROTECTED_ROLES = { "owners" => "owner" }.freeze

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

  def self.visible_to(user, action:)
    return none unless user.allow?(:groups, action, scope: :own)

    if user.allow?(:groups, action, scope: :all)
      all
    else
      joins(:memberships).where(memberships: { organizations_user_id: user.id }).distinct
    end
  end

  private
  def user_class = Organizations::User
  def role_class = Organizations::Role
  def member_key = :organizations_user_id

  def last_member_error
    :last_owner if identifier == "owners"
  end

  def assignable_user_ids(actor)
    Organizations::User.visible_to(actor, action: :read).pluck(:id) | organizations_user_ids
  end

  def add_member!(id)
    memberships.find_or_create_by!(organizations_user_id: id)
  end

  # Only roles the actor can see, plus those already linked.
  def assignable_roles?(_roles, ids, actor)
    allowed_ids = Organizations::Role.visible_to(actor, action: :read).pluck(:id) | role_ids
    return true if ids.all? { |id| allowed_ids.include?(id) }

    errors.add(:base, :escalation)
    false
  end
end
