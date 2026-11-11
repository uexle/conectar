class Tenant::EmailsController < TenantController
  include Activity::Browsing

  require_permission "emails"

  private
  def activity_kind = :emails
  def activity_scope = Organizations::MailDelivery
  def activity_host = :tenant
end
