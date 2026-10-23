class Organizations::Project < Tenancy::Record
  include Audit::Auditable
  include Formable::Presentable
  include Formable::Queryable

  has_identifier

  shown_by :id, :name, :identifier
  edited_by :name
  created_with :name

  PLAN_LIMIT = 5

  listed_by columns: %w[id name identifier],
            types: { id: :integer, name: :text, identifier: :text },
            search: %w[name],
            sorts: %w[id name identifier],
            default_sort: "id"

  has_many :models, class_name: "Organizations::Model", inverse_of: :project, dependent: :destroy

  audited trail: Organizations::AuditEvent

  normalizes :name, with: ->(name) { name.to_s.strip }

  validates :name, presence: true
  validate :within_plan_limit, on: :create

  def self.plan_limit_reached?
    return false unless Platform::Organization.limited_for?(Tenancy::Record.current_tenant)

    count >= PLAN_LIMIT
  end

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
    return if user.allow?(:schema, :manage, project: identifier)

    role = Organizations::Role.create!(name: name)
    role.permissions.create!(project: identifier, resource: "*", action: "manage", scope: "all")
    group = Organizations::Group.create!(name: name)
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
    user.reload
  end

  private
  def within_plan_limit
    errors.add(:base, :plan_limit) if self.class.plan_limit_reached?
  end
end
