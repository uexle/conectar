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

  # The tenant's open sign up by email code (Tenant::RegistrationEmailCodesController): the account
  # the code staged, verified, in `members`. Without `password` (turned off since the code was sent)
  # it is created without one. Nil when the code is wrong; not persisted when it cannot be created.
  def self.sign_up_with_email_code(email:, code:, nonce:, password:)
    record = Organizations::EmailCode.verify(purpose: :sign_up, email:, code:, nonce:)
    return unless record

    staged = record.payload.symbolize_keys.slice(:first_name, :last_name, *(:password_digest if password))
    create(email:, email_verified_at: Time.current, **staged)
  rescue ActiveRecord::RecordNotUnique
    new(email:)
  end

  # The tenant's open sign up with Google (Tenant::GoogleSignUpsController): a verified account in
  # `members`, without a password, linked to the `sub`. Nil when the email has an account here or the
  # `sub` is linked already (never a link to an existing account: that is the sign-in's), or the plan is full.
  def self.sign_up_with_google(sub:, email:, first_name:, last_name:)
    return if sub.blank? || email.blank?
    return if Organizations::Identity.exists?(provider: Organizations::Identity::PROVIDER, uid: sub)

    transaction do
      user = create!(email:, first_name:, last_name:, email_verified_at: Time.current)
      user.identities.create!(provider: Organizations::Identity::PROVIDER, uid: sub)
      user
    end
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    nil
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

  # Never came in: no Session now and no `session.signed_in` in the trail (signing out deletes the
  # Session; the event stays).
  def self.never_signed_in
    signed_in = Organizations::AuditEvent.where(action: "session.signed_in", auditable_type: name).where.not(auditable_id: nil)
    where.not(id: Organizations::Session.select(:organizations_user_id)).where.not(id: signed_in.select(:auditable_id))
  end

  def name
    "#{first_name} #{last_name}"
  end

  # When the person was last here before `session`: the latest activity of her other Sessions or her
  # latest sign-out before it (signing out deletes the Session). Nil when nothing says so.
  def previous_visit_at(session)
    seen = sessions.where.not(id: session.id).maximum(:last_seen_at)
    left = own_sign_events("session.signed_out", before: session).maximum(:created_at)
    [ seen, left ].compact.max
  end

  # Her first Session: no earlier visit and no earlier sign-in.
  def first_session?(session)
    previous_visit_at(session).nil? && !own_sign_events("session.signed_in", before: session).exists?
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

  # Whether a member of `owners` would have no usable way in with these sign-in methods (Settings →
  # Authentication): a code reaches every account; a password, only who has one; Google, only who linked it.
  def self.owners_locked_out?(password:, email_code:, google:)
    return false if email_code

    owners = joins(:groups).where(organizations_groups: { identifier: "owners" })
    owners = owners.where(password_digest: nil) if password
    owners = owners.where.not(id: Organizations::Identity.select(:organizations_user_id)) if google
    owners.exists?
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
  def own_sign_events(action, before:)
    Organizations::AuditEvent.where(action:, auditable_type: self.class.name, auditable_id: id, created_at: ...before.created_at)
  end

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
