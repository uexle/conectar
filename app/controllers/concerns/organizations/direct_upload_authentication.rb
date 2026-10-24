module Organizations::DirectUploadAuthentication
  extend ActiveSupport::Concern

  include RateLimits

  included do
    before_action :require_tenant_direct_upload_session!
    before_action :reject_oversized_direct_upload, only: :create
    limit_rate :direct_uploads, only: :create, by: -> { Current.organizations_user.id }, with: -> { head :too_many_requests }
  end

  private
  def require_tenant_direct_upload_session!
    return head :unauthorized unless Tenancy::Host.kind(request.host) == :tenant

    token = cookies.signed[:session_token]
    session = Organizations::Session.live_from_signed_id(token)
    unless session
      cookies.delete(:session_token) if token.present?
      return head :unauthorized
    end

    Current.session = session
    session.record_activity!
  end

  def reject_oversized_direct_upload
    size = params.dig(:blob, :byte_size).to_i
    return if size.positive? && size <= Organizations::Model::Entry::FILE_MAX_BYTES

    head :unprocessable_entity
  end
end
