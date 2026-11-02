class Staff::AccountsController < StaffController
  include AccountSettings

  private
  def account_host = :staff
end
