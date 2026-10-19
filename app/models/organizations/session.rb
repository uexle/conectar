class Organizations::Session < Tenancy::Record
  include Authentication::SessionLifecycle

  belongs_to :organizations_user, class_name: "Organizations::User", inverse_of: :sessions
end
