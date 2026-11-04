class Staff::SessionsController < ApplicationController
  include Authentication::SignIn

  private
  def user_class
    Platform::User
  end

  def login_path_for_session
    staff_login_path
  end

  def session_home_path
    staff_login_path
  end

  def session_i18n_scope
    "staff_sessions.new"
  end

  def session_allowed?(user)
    user.admin?
  end

  def auth_card_header = { admin: true }
end
