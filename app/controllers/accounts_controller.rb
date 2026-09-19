class AccountsController < ApplicationController
  layout "dashboard"
  include AccountSettings

  private
  def account_settings_path = account_path
end
