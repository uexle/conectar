class Staff::EmailsController < StaffController
  include Activity::Browsing

  require_permission "emails"

  private
  def activity_kind = :emails
  def activity_scope
    params[:period] == "24h" ? Platform::MailDelivery.where(created_at: 24.hours.ago..) : Platform::MailDelivery.all
  end

  def activity_query = super.merge(params.permit(:period).to_h.symbolize_keys.compact_blank)
  def activity_host = :staff
end
