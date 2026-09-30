class StaffAccountsController < StaffController
  include AccountSettings

  private
  def account_settings_path = staff_account_path
end
