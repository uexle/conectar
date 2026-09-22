class Organizations::Group < Tenancy::Record
  include Authorization::Graph
  include Authorization::Shield
  include Forms::Modal
  include Listings::Queryable
  include Shows::Presentable

  PROTECTED_IDENTIFIERS = %w[owners members].freeze

  created_from_modal :identifier
  listed_by columns: %w[identifier], search: %w[identifier], sorts: %w[identifier], default_sort: "identifier"
  shown_by :identifier

  DEFAULT_IDENTIFIER = "members"

  has_many :organizations_users, through: :memberships, source: :organizations_user,
           class_name: "Organizations::User"

  validates :identifier, presence: true, uniqueness: true

  def self.default
    find_by!(identifier: DEFAULT_IDENTIFIER)
  end
end
