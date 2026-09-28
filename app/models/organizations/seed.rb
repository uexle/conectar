class Organizations::Seed
  def self.call(email:, first_name:, last_name:, password_digest:, project_name:)
    new(email:, first_name:, last_name:, password_digest:, project_name:).call
  end

  def initialize(email:, first_name:, last_name:, password_digest:, project_name:)
    @email = email
    @first_name = first_name
    @last_name = last_name
    @password_digest = password_digest
    @project_name = project_name
  end

  def call
    owners = Organizations::Group.provision_identifier!("owners", name: "Owners")
    members = Organizations::Group.provision_identifier!("members", name: "Members")
    owner_role = Organizations::Role.provision_identifier!("owner", name: "Owner")
    member_role = Organizations::Role.provision_identifier!("member", name: "Member")

    owners.group_roles.find_or_create_by!(role: owner_role)
    members.group_roles.find_or_create_by!(role: member_role)
    owner_role.permissions.find_or_create_by!(project: "*", resource: "*", action: "manage", scope: "all")
    member_role.permissions.find_or_create_by!(project: "*", resource: "groups", action: "read", scope: "own")

    clone_owner(owners)
    Organizations::Project.create!(name: project_name)
  end

  private
  attr_reader :email, :first_name, :last_name, :password_digest, :project_name

  def clone_owner(owners)
    owner = Organizations::User.new(
      email:,
      first_name:,
      last_name:,
      skip_default_group: true
    )
    owner.password_digest = password_digest
    owner.save!
    owner.memberships.create!(group: owners)
  end
end
