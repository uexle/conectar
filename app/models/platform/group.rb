class Platform::Group < ApplicationRecord
  include Authorization::Graph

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
