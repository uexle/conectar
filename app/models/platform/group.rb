class Platform::Group < ApplicationRecord
  include Audit::Auditable
  include Authorization::GroupAssignment
  include Authorization::Graph
  include Tenancy::Identifier
  include Formable::Presentable
  include Formable::Queryable

  has_identifier
  protect_identifiers "users", "admins"
  audited trail: Platform::AuditEvent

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
  PROTECTED_ROLES = { "admins" => "staff", "users" => "member" }.freeze

  scope :restricted, -> { where(restricted: true) }

  normalizes :name, with: ->(value) { value.to_s.strip }
  validates :name, presence: true
  validate :default_group_is_open

  def replace_roles!(...)
    super
  rescue ActiveRecord::RecordInvalid
    errors.add(:base, :restricted_role)
    false
  end

  private
  def default_group_is_open
    return unless restricted?
    return unless identifier == DEFAULT_IDENTIFIER

    errors.add(:restricted, :invalid)
  end

  def user_class = Platform::User
  def role_class = Platform::Role
  def member_key = :platform_user_id

  def last_member_error
    :last_admin if restricted?
  end

  def assignable_user_ids(actor)
    Platform::User.pluck(:id) | platform_user_ids if actor.allow?(:platform_users, :read)
  end

  def add_member!(id)
    return if memberships.exists?(platform_user_id: id)

    if restricted?
      Platform::Membership.grant_restricted!(platform_user: Platform::User.find(id), group: self)
    else
      memberships.create!(platform_user_id: id)
    end
  end

  # An open group (portal users) takes only roles that stay on portal resources.
  def assignable_roles?(roles, _ids, _actor)
    return true if restricted?
    return true if roles.none? { |role| role.permissions.any? { |permission| !Platform::Permission.portal_resource?(permission.resource) } }

    errors.add(:base, :restricted_role)
    false
  end
end
