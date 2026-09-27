class Platform::User < ApplicationRecord
  include AccountProfile
  include Authenticatable
  include Authorization::Authorizable
  include Formable::Presentable
  include Formable::Queryable

  shown_by :id, :first_name, :last_name, :email
  edited_by :first_name, :last_name, :email, :password, :password_confirmation
  created_with :first_name, :last_name, :email, :password, :password_confirmation

  listed_by columns: %w[id first_name last_name email],
            search: %w[first_name last_name email],
            sorts: %w[id email],
            default_sort: "id"

  has_many :sessions, class_name: "Platform::Session", foreign_key: :platform_user_id,
           dependent: :destroy, inverse_of: :platform_user
  has_many :memberships, foreign_key: :platform_user_id, dependent: :destroy, inverse_of: :platform_user
  has_many :groups, through: :memberships
  has_one :organization, class_name: "Platform::Organization",
          foreign_key: :created_by_platform_user_id, inverse_of: :created_by, dependent: :restrict_with_exception

  attr_accessor :skip_default_group

  after_create :assign_default_group, unless: :skip_default_group

  validates :first_name, :last_name, :email, presence: true
  validates :email, uniqueness: true

  def admin?
    groups.merge(Platform::Group.restricted).exists?
  end

  def name
    "#{first_name} #{last_name}"
  end

  def removable?
    organization.nil?
  end

  def remove
    unless removable?
      errors.add(:base, :restricted)
      return false
    end

    destroy
  end

  private
  def assign_default_group
    memberships.create!(group: Platform::Group.default)
  end
end
