class Staff::EmailsController < StaffController
  include Activity::Browsing

  require_permission "emails"

  private
  def activity_kind = :emails
  def activity_scope = Platform::MailDelivery
  def activity_host = :staff
end
