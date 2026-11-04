class Portal::SessionEmailCodesController < ApplicationController
  include Authentication::CodeSignIn

  private
  def user_class = Platform::User
  def entry_path = session_email_code_path
  def restart_path = new_session_email_code_path
  def login_return_path = login_path
end
