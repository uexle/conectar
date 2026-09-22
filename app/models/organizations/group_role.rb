class Organizations::GroupRole < Tenancy::Record
  belongs_to :group, inverse_of: :group_roles
  belongs_to :role, inverse_of: :group_roles

  validates :role_id, uniqueness: { scope: :group_id }
end
