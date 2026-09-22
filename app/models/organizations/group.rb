class Organizations::Group < Tenancy::Record
  include Authorization::Graph

  DEFAULT_IDENTIFIER = "members"

  has_many :organizations_users, through: :memberships, source: :organizations_user,
           class_name: "Organizations::User"

  validates :identifier, presence: true, uniqueness: true

  def self.default
    find_by!(identifier: DEFAULT_IDENTIFIER)
  end
end
