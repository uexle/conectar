class Platform::User < ApplicationRecord
  include Authenticatable
  include Authorization::Authorizable

  DEFAULT_APPEARANCE = "system"
  APPEARANCES = %w[system light dark].freeze

  has_many :sessions, class_name: "Platform::Session", foreign_key: :platform_user_id,
           dependent: :destroy, inverse_of: :platform_user
  has_many :memberships, foreign_key: :platform_user_id, dependent: :destroy, inverse_of: :platform_user
  has_many :groups, through: :memberships
  has_one :organization, class_name: "Platform::Organization",
          foreign_key: :created_by_platform_user_id, inverse_of: :created_by, dependent: :restrict_with_exception

  attr_accessor :skip_default_group

  after_initialize :assign_default_appearance, if: :new_record?
  after_create :assign_default_group, unless: :skip_default_group

  validates :first_name, :last_name, :email, presence: true
  validates :email, uniqueness: true
  validates :locale, inclusion: { in: I18n.available_locales.map(&:to_s) }, allow_nil: true
  validates :appearance, inclusion: { in: APPEARANCES }
  validates :password_confirmation, presence: true, if: -> { persisted? && password.present? }
  validates :password_challenge, presence: true, if: -> { persisted? && password.present? }, on: :account

  def admin?
    groups.merge(Platform::Group.restricted).exists?
  end

  def name
    "#{first_name} #{last_name}"
  end

  private
  def assign_default_appearance
    self.appearance = DEFAULT_APPEARANCE if appearance.blank?
  end

  def assign_default_group
    memberships.create!(group: Platform::Group.default)
  end
end
