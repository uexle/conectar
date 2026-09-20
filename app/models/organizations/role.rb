class Organizations::Role < Tenancy::Record
  has_many :group_roles, dependent: :destroy, inverse_of: :role
  has_many :groups, through: :group_roles
  has_many :permissions, dependent: :destroy, inverse_of: :role

  validates :identifier, presence: true, uniqueness: true
end
