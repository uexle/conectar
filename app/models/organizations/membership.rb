class Organizations::Membership < Tenancy::Record
  belongs_to :group, inverse_of: :memberships
  belongs_to :organizations_user, class_name: "Organizations::User", inverse_of: :memberships

  validates :organizations_user_id, uniqueness: { scope: :group_id }
end
