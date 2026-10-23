module Authorization::Graph
  extend ActiveSupport::Concern

  included do
    has_many :memberships, dependent: :destroy, inverse_of: :group
    has_many :group_roles, dependent: :destroy, inverse_of: :group
    has_many :roles, through: :group_roles
    has_many :permissions, through: :roles
  end
end
