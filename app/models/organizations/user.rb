class Organizations::User < Tenancy::Record
  include AccountProfile
  include Audit::Auditable
  include Authentication::Authenticatable
  include Authentication::EmailVerifiable
  include Authorization::Authorizable
  include Formable::Queryable

  PLAN_LIMIT = 15

  queried_by types: { id: :integer, first_name: :text, last_name: :text, email: :text },
             search: %w[first_name last_name email],
             sorts: %w[id email],
             default_sort: "id"

  has_many :sessions, class_name: "Organizations::Session", foreign_key: :organizations_user_id,
           dependent: :destroy, inverse_of: :organizations_user
  has_many :email_codes, class_name: "Organizations::EmailCode", dependent: :delete_all, inverse_of: :user
  has_many :identities, class_name: "Organizations::Identity", foreign_key: :organizations_user_id,
           dependent: :delete_all, inverse_of: :user
  has_many :memberships, foreign_key: :organizations_user_id, dependent: :destroy, inverse_of: :organizations_user
  has_many :groups, through: :memberships
  has_many :permissions, through: :groups

  audited trail: Organizations::AuditEvent

  attr_accessor :skip_default_group

  after_create :assign_default_group, unless: :skip_default_group

  validates :first_name, :last_name, :email, presence: true
  validates :email, uniqueness: true, if: :new_record?
  validate :within_plan_limit, on: :create

  def self.plan_limit_reached?
    return false unless Platform::Organization.limited_for?(Tenancy::Record.current_tenant)

    count >= PLAN_LIMIT
  end

  def self.visible_to(user, action:)
    return none unless user.allow?(:users, action, scope: :own)

    if user.allow?(:users, action, scope: :all)
      all
    else
      # Own: users who already belong to groups the actor can read — not the whole tenant.
      group_ids = Organizations::Group.visible_to(user, action: :read).select(:id)
      joins(:memberships).where(memberships: { group_id: group_ids }).distinct
    end
  end

  def name
    "#{first_name} #{last_name}"
  end

  def audit_label = "#{name} (#{email})"

  def permitted_project_identifiers(**context)
    authorization_checker.permitted_project_identifiers(**context)
  end

  def permitted_project?(identifier)
    identifiers = permitted_project_identifiers
    identifiers == :all || identifiers.include?(identifier.to_s)
  end

  def accessible_projects
    Organizations::Project.visible_to(self)
  end

  # The only member of `owners`, if it has one. The same SQL for every row of a page, so the query
  # cache answers it once per request.
  def self.sole_owner_id
    owners = Organizations::Group.find_by(identifier: "owners")
    ids = owners ? owners.memberships.limit(2).pluck(:organizations_user_id) : []
    ids.first if ids.one?
  end

  def sole_owner?
    id == self.class.sole_owner_id
  end

  def removable?(actor: nil)
    return false if actor && actor.id == id
    return false if sole_owner?

    true
  end

  def remove(actor: nil)
    unless removable?(actor:)
      errors.add(:base, sole_owner? ? :last_owner : :self)
      return false
    end

    destroy
  end

  private
  def authorization_checker_class
    Organizations::Checker
  end

  def assign_default_group
    memberships.create!(group: Organizations::Group.default)
  end

  def within_plan_limit
    errors.add(:base, :plan_limit) if self.class.plan_limit_reached?
  end
end
