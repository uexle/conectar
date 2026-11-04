class Organizations::Session < Tenancy::Record
  include Authentication::SessionLifecycle

  belongs_to :organizations_user, class_name: "Organizations::User", inverse_of: :sessions

  private
  def cable_identifiers = { current_tenant: tenant, current_platform_user: nil, current_user: organizations_user }
end
