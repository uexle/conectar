class Platform::Group < ApplicationRecord
  include Authorization::Graph
  include Authorization::Shield
  include Forms::Modal
  include Listings::Queryable
  include Shows::Presentable

  PROTECTED_IDENTIFIERS = %w[users admins].freeze

  created_from_modal :identifier, :restricted
  listed_by columns: %w[identifier restricted], search: %w[identifier], sorts: %w[identifier], default_sort: "identifier"
  shown_by :identifier, :restricted

  has_many :platform_users, through: :memberships, source: :platform_user, class_name: "Platform::User"

  # TODO: persist which group new portal users join (admin setting). Identifier is fixed until then.
  DEFAULT_IDENTIFIER = "users"

  scope :restricted, -> { where(restricted: true) }

  validates :identifier, presence: true, uniqueness: true
  validate :default_group_is_open

  def self.default
    find_by!(identifier: DEFAULT_IDENTIFIER)
  end

  private
  def default_group_is_open
    return unless restricted?
    return unless identifier == DEFAULT_IDENTIFIER

    errors.add(:restricted, :invalid)
  end
end
