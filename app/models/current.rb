class Current < ActiveSupport::CurrentAttributes
  attribute :session
  attribute :api_user
  attribute :request_id
  attribute :source
  attribute :ip_address

  def platform_user
    session.try(:platform_user)
  end

  def organizations_user
    api_user || session.try(:organizations_user)
  end
end
