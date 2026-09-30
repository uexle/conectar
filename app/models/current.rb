class Current < ActiveSupport::CurrentAttributes
  attribute :session

  def platform_user
    session.try(:platform_user)
  end

  def organizations_user
    session.try(:organizations_user)
  end
end
