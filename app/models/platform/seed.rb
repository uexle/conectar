class Platform::Seed
  STAFF_PERMISSIONS = {
    "organizations" => %w[ manage ],
    "platform_users" => %w[ manage ],
    "billing" => %w[ manage ],
    "groups" => %w[ manage ],
    "roles" => %w[ manage ],
    "emails" => %w[ read ],
    "audit" => %w[ read ],
    "settings" => %w[ read update ]
  }.freeze

  def self.call(email: Platform::StaffCredentials.email)
    new(email).call
  end

  def self.bootstrapped?
    Platform::Group.exists?(identifier: "admins")
  end

  def initialize(email)
    @email = email
  end

  def call
    users_group = Platform::Group.provision_identifier!("users", name: "Users")
    admins_group = Platform::Group.provision_identifier!("admins", name: "Admins")
    admins_group.update!(restricted: true) unless admins_group.restricted?

    member = Platform::Role.provision_identifier!("member", name: "Member")
    staff = Platform::Role.provision_identifier!("staff", name: "Staff")

    users_group.group_roles.find_or_create_by!(role: member)
    admins_group.group_roles.find_or_create_by!(role: staff)

    seed_permissions(staff, STAFF_PERMISSIONS)
    seed_staff(admins_group)
  end

  private
  attr_reader :email

  def seed_permissions(role, matrix)
    matrix.each do |resource, actions|
      actions.each do |action|
        role.permissions.find_or_create_by!(resource: resource, action: action)
      end
    end
  end

  def seed_staff(admins_group)
    user = Platform::User.find_or_initialize_by(email: email)
    if user.new_record?
      user.assign_attributes(
        first_name: "Ops",
        last_name: "Connectar",
        password: Platform::StaffCredentials.password || SecureRandom.base58(24),
        skip_default_group: true
      )
      user.save!
    else
      Platform::StaffCredentials.sync!(email: email)
    end

    return if Platform::Membership.exists?(platform_user: user, group: admins_group)

    Platform::Membership.grant_restricted!(platform_user: user, group: admins_group)
  end
end
