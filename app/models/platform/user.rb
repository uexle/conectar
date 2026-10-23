class Platform::User < ApplicationRecord
  include AccountProfile
  include Audit::Auditable
  include Authentication::Authenticatable
  include Authentication::EmailVerifiable
  include Authorization::Authorizable
  include Formable::Presentable
  include Formable::Queryable

  shown_by :id, :first_name, :last_name, :email, :password_status, :email_status
  edited_by :first_name, :last_name, :password, :password_confirmation
  created_with :first_name, :last_name, :email, :password, :password_confirmation

  listed_by columns: %w[id first_name last_name email],
            types: { id: :integer, first_name: :text, last_name: :text, email: :text },
            search: %w[first_name last_name email],
            sorts: %w[id email],
            default_sort: "id"

  has_many :sessions, class_name: "Platform::Session", foreign_key: :platform_user_id,
           dependent: :destroy, inverse_of: :platform_user
  has_many :identities, class_name: "Platform::Identity", foreign_key: :platform_user_id,
           dependent: :destroy, inverse_of: :user
  has_many :email_codes, class_name: "Platform::EmailCode", dependent: :delete_all, inverse_of: :user
  has_many :memberships, foreign_key: :platform_user_id, dependent: :destroy, inverse_of: :platform_user
  has_many :groups, through: :memberships
  has_many :permissions, through: :groups
  has_one :organization, class_name: "Platform::Organization",
          foreign_key: :created_by_platform_user_id, inverse_of: :created_by, dependent: :restrict_with_exception

  audited trail: Platform::AuditEvent

  attr_accessor :skip_default_group

  after_create :assign_default_group, unless: :skip_default_group

  validates :first_name, :last_name, :email, presence: true
  validates :email, uniqueness: true, if: :new_record?

  # Creates the staged account once the sign_up code is right: verified, default group, with or
  # without a password (the payload holds only the bcrypt digest). Returns nil for a wrong code.
  def self.sign_up_with_email_code(email:, code:, nonce:)
    record = Platform::EmailCode.verify(purpose: :sign_up, email:, code:, nonce:)
    return unless record

    create(email:, email_verified_at: Time.current,
      **record.payload.symbolize_keys.slice(:first_name, :last_name, :password_digest))
  rescue ActiveRecord::RecordNotUnique
    new(email:).tap { |user| user.errors.add(:email, :taken) }
  end

  def admin?
    groups.merge(Platform::Group.restricted).exists?
  end

  def name
    "#{first_name} #{last_name}"
  end

  def audit_label = "#{name} (#{email})"

  def removable?(actor: nil)
    return false if actor && actor.id == id

    organization.nil?
  end

  def remove(actor: nil)
    unless removable?(actor:)
      errors.add(:base, actor&.id == id ? :self : :restricted)
      return false
    end

    destroy
  end

  private
  def assign_default_group
    memberships.create!(group: Platform::Group.default)
  end
end
