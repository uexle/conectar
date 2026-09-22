class Organizations::Project < Tenancy::Record
  include Forms::Modal
  include Listings::Queryable
  include Shows::Presentable

  created_from_modal :name
  shown_by :id, :name, :identifier

  IDENTIFIER_LENGTH = 12
  IDENTIFIER_FORMAT = /\A[a-z0-9]{#{IDENTIFIER_LENGTH}}\z/
  PLAN_LIMIT = 5

  listed_by columns: %w[id name identifier],
            search: %w[name],
            sorts: %w[id name identifier],
            default_sort: "id"

  before_validation :assign_identifier, on: :create

  attr_readonly :identifier

  normalizes :name, with: ->(name) { name.to_s.strip }

  validates :name, presence: true
  validates :identifier, uniqueness: true, format: { with: IDENTIFIER_FORMAT }, allow_blank: true
  validate :within_plan_limit, on: :create

  def self.visible_to(user, resource: nil, action: nil)
    identifiers = user.permitted_project_identifiers(resource:, action:)
    return order(:id) if identifiers == :all

    where(identifier: identifiers).order(:id)
  end

  def self.current_for(user, identifier:)
    scope = visible_to(user)
    (identifier.present? && scope.find_by(identifier:)) || scope.first
  end

  def self.create_for(user, name:)
    project = create(name:)
    project.grant_manage_to(user) if project.persisted?
    project
  end

  def to_param = identifier

  def remove
    if self.class.count <= 1
      errors.add(:base, :last)
      return false
    end

    destroy
    destroyed?
  end

  def grant_manage_to(user)
    return if user.allow?(:projects, :manage, project: identifier)

    role = Organizations::Role.create!(identifier: "project-#{identifier}")
    role.permissions.create!(project: identifier, resource: "*", action: "manage", scope: "all")
    group = Organizations::Group.create!(identifier: "project-#{identifier}")
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
  end

  private
  def assign_identifier
    return if identifier.present?

    self.identifier = generate_identifier
  end

  def generate_identifier
    loop do
      token = SecureRandom.base36(IDENTIFIER_LENGTH)
      break token unless self.class.exists?(identifier: token)
    end
  end

  def within_plan_limit
    errors.add(:base, :plan_limit) if self.class.count >= PLAN_LIMIT
  end
end
