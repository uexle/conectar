class Organizations::User < Tenancy::Record
  include AccountProfile
  include Authenticatable
  include Authorization::Authorizable

  has_many :sessions, class_name: "Organizations::Session", foreign_key: :organizations_user_id,
           dependent: :destroy, inverse_of: :organizations_user
  has_many :memberships, foreign_key: :organizations_user_id, dependent: :destroy, inverse_of: :organizations_user
  has_many :groups, through: :memberships

  attr_accessor :skip_default_group

  after_create :assign_default_group, unless: :skip_default_group

  validates :first_name, :last_name, :email, presence: true
  validates :email, uniqueness: true

  def name
    "#{first_name} #{last_name}"
  end

  def chrome_role
    identifiers = groups.pluck(:identifier)
    return "owner" if identifiers.include?("owners")
    return "member" if identifiers.include?(Organizations::Group::DEFAULT_IDENTIFIER)

    "user"
  end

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

  private
  def authorization_checker_class
    Organizations::Checker
  end

  def assign_default_group
    memberships.create!(group: Organizations::Group.default)
  end
end
