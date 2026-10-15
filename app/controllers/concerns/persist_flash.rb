module PersistFlash
  extend ActiveSupport::Concern

  private
  def notice_created!(now: false) = assign_persist_notice(:created, now:)
  def notice_updated!(now: false) = assign_persist_notice(:updated, now:)
  def notice_deleted!(now: false) = assign_persist_notice(:deleted, now:)
  def notice_published!(now: false) = assign_persist_notice(:published, now:)
  def notice_organization_requested!(now: false) = assign_persist_notice(:organization_requested, now:)
  def notice_organization_canceled!(now: false) = assign_persist_notice(:organization_canceled, now:)

  def assign_persist_notice(key, now: false)
    message = t("flash.#{key}")
    if now
      flash.now[:notice] = message
    else
      flash[:notice] = message
    end
  end
end
