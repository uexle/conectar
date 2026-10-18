module SuccessToast
  extend ActiveSupport::Concern

  private
  def toast_created!(now: false) = assign_success_toast(:created, now:)
  def toast_updated!(now: false) = assign_success_toast(:updated, now:)
  def toast_deleted!(now: false) = assign_success_toast(:deleted, now:)
  def toast_published!(now: false) = assign_success_toast(:published, now:)
  def toast_organization_requested!(now: false) = assign_success_toast(:organization_requested, now:)
  def toast_organization_canceled!(now: false) = assign_success_toast(:organization_canceled, now:)
  def toast_account_updated!(now: false) = assign_success_toast(:account_updated, now:)
  def toast_settings_updated!(now: false) = assign_success_toast(:settings_updated, now:)
  def toast_password_reset_sent!(now: false) = assign_success_toast(:password_reset_sent, now:)
  def toast_password_reset!(now: false) = assign_success_toast(:password_reset, now:)

  def assign_success_toast(key, now: false)
    message = t("flash.#{key}")
    if now
      flash.now[:notice] = message
    else
      flash[:notice] = message
    end
  end
end
