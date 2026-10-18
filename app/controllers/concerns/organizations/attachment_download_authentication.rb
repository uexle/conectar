module Organizations::AttachmentDownloadAuthentication
  extend ActiveSupport::Concern

  included do
    prepend_before_action :authorize_attachment_download
    after_action :privatize_attachment_download, if: -> { action_name == "show" }
  end

  private
  def authorize_attachment_download
    return if request.put?

    return head :unauthorized unless Tenancy::Host.kind(request.host) == :tenant

    blob = download_blob
    return if blob == :unsigned
    return head :not_found unless blob

    status = download_status_for(blob)
    head status unless status == :ok
  end

  def privatize_attachment_download
    response.cache_control.replace(private: true, no_store: true)
  end

  def download_blob
    if is_a?(ActiveStorage::DiskController) && params[:encoded_key].present?
      key = decode_verified_key
      return :unsigned unless key

      return ActiveStorage::Blob.find_by(key: key[:key])
    end

    signed = params[:signed_id].presence || params[:signed_blob_id].presence
    return :unsigned if signed.blank?

    ActiveStorage::Blob.find_signed!(signed)
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    nil
  end

  def download_status_for(blob)
    api_result = api_credential
    return :bad_request if api_result == :mixed

    combine_download_status(
      credential_read_status(session_credential, blob, api: false),
      credential_read_status(api_result, blob, api: true)
    )
  end

  def credential_read_status(result, blob, api:)
    return if result == :absent
    return :unauthorized if result == :unauthorized
    return :forbidden if api && !result.allow?(:api, :read, project: "*")

    Organizations::Model::Entry.attachment_read_status(result, blob)
  end

  def combine_download_status(session_status, api_status)
    present = [ session_status, api_status ].compact
    return :unauthorized if present.empty?
    return present.first if present.one?
    return :ok if present.all?(:ok)
    return :unauthorized if present.include?(:unauthorized)
    return :forbidden if present.include?(:forbidden)

    :not_found
  end

  def session_credential
    token = cookies.signed[:session_token]
    return :absent if token.blank?

    session = Organizations::Session.live_from_signed_id(token)
    unless session
      cookies.delete(:session_token)
      return :unauthorized
    end

    Current.session = session
    session.record_activity!
    session.organizations_user
  end

  def api_credential
    header = request.authorization.to_s
    return :absent if header.blank?
    return :mixed if header.match?(/Bearer\s+\S+/i) && header.match?(/Basic\s+\S+/i)

    setting = access_setting_for_download
    return :unauthorized unless setting

    if (token = header[/\ABearer (.+)\z/i, 1])
      return :unauthorized unless setting.jwt_enabled?

      Access::Token.verify(token) || :unauthorized
    elsif header.match?(/\ABasic /i)
      return :unauthorized unless setting.basic_enabled?

      email, password = ActionController::HttpAuthentication::Basic.user_name_and_password(request)
      Organizations::User.authenticate_by(email:, password:) || :unauthorized
    else
      :unauthorized
    end
  end

  def access_setting_for_download
    Access::Setting.current
  rescue ActiveRecord::RecordNotFound
    nil
  end
end
