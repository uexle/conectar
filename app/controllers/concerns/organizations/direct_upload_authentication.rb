module Organizations::DirectUploadAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :require_tenant_direct_upload_session!
    before_action :rate_limit_direct_uploads, only: :create
  end

  private
  def require_tenant_direct_upload_session!
    return head :unauthorized unless Tenancy::Host.kind(request.host) == :tenant

    token = cookies.signed[:session_token]
    session = Organizations::Session.find_signed(token) if token.present?
    return head :unauthorized unless session

    Current.session = session
  end

  # Same window as sign-in/sign-up; higher ceiling for multi-file forms (one request per blob).
  # Uses Rails.cache at request time so the limit follows config.cache_store (and test overrides).
  def rate_limit_direct_uploads
    rate_limiting(
      to: 30,
      within: 3.minutes,
      by: -> { Current.organizations_user.id },
      with: -> { head :too_many_requests },
      store: Rails.cache,
      name: "direct_uploads",
      scope: "active_storage/direct_uploads"
    )
  end
end
