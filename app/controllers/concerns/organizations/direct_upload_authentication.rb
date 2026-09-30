module Organizations::DirectUploadAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :require_tenant_direct_upload_session!
  end

  private
  def require_tenant_direct_upload_session!
    return head :unauthorized unless Tenancy::Host.kind(request.host) == :tenant

    token = cookies.signed[:session_token]
    session = Organizations::Session.find_signed(token) if token.present?
    return head :unauthorized unless session

    Current.session = session
  end
end
