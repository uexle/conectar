module Api::Authentication
  extend ActiveSupport::Concern

  include Authentication::Auditing

  WINDOW = 3.minutes
  TOKENS_LIMIT = 10
  BASIC_FAIL_LIMIT = 10
  BASIC_OK_LIMIT = 120
  JWT_INVALID_LIMIT = 30
  JWT_VALID_LIMIT = 300
  JSON_FILE_LIMIT = 30

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :authenticate_api!, **options
      skip_before_action :reject_without_api_permission!, **options
    end
  end

  private
  def audit_trail
    Organizations::AuditEvent
  end

  def isolate_from_cookie_session
    Current.session = nil
  end

  def reject_mixed_authorization
    raw = request.authorization.to_s
    return unless raw.match?(/Bearer\s+\S+/i) && raw.match?(/Basic\s+\S+/i)

    render_api_error(status: :bad_request, code: "validation", messages: I18n.t("api.errors.validation"))
  end

  def authenticate_api!
    return render_unavailable unless access_setting

    if bearer_token
      authenticate_bearer
    elsif basic_credentials
      authenticate_basic
    else
      render_unauthorized
    end
  end

  def reject_without_api_permission!
    return if Current.api_user.allow?(:api, :read, project: "*")

    render_forbidden
  end

  def authenticate_bearer
    return render_unauthorized unless access_setting.jwt_enabled?
    return render_rate_limited if rate_limit_exceeded?(:jwt_invalid, by: request.remote_ip, to: JWT_INVALID_LIMIT)

    user = Access::Token.verify(bearer_token)
    unless user
      api_rate_hit!(:jwt_invalid, by: request.remote_ip)
      audit_failed_attempt("token.failed", metadata: { kind: :jwt })
      return render_unauthorized
    end

    accept_api_user(user, bucket: :jwt_valid, to: JWT_VALID_LIMIT)
  end

  def authenticate_basic
    return render_unauthorized unless access_setting.basic_enabled?
    return render_rate_limited if rate_limit_exceeded?(:basic_fail, by: request.remote_ip, to: BASIC_FAIL_LIMIT)

    email, password = basic_credentials
    user = Organizations::User.authenticate_by(email:, password:)
    unless user
      api_rate_hit!(:basic_fail, by: request.remote_ip)
      audit_failed_attempt("token.failed", email:, user: Organizations::User.find_by(email:), metadata: { kind: :basic })
      return render_unauthorized
    end

    accept_api_user(user, bucket: :basic_ok, to: BASIC_OK_LIMIT)
  end

  def accept_api_user(user, bucket:, to:)
    return render_rate_limited if rate_limit_exceeded?(bucket, by: user.id, to:)

    api_rate_hit!(bucket, by: user.id)
    Current.api_user = user
    apply_user_locale
  end

  def access_setting
    @access_setting ||= Access::Setting.current
  rescue ActiveRecord::RecordNotFound
    nil
  end

  def bearer_token
    request.authorization.to_s[/\ABearer (.+)\z/i, 1]
  end

  def basic_credentials
    return unless request.authorization.to_s.match?(/\ABasic /i)

    ActionController::HttpAuthentication::Basic.user_name_and_password(request)
  end

  def rate_limit_token_mint
    return render_rate_limited if rate_limit_exceeded?(:tokens, by: request.remote_ip, to: TOKENS_LIMIT)

    api_rate_hit!(:tokens, by: request.remote_ip)
  end

  def rate_limit_exceeded?(name, by:, to:)
    api_rate_count(name, by) >= to
  end

  def api_rate_hit!(name, by:)
    key = api_rate_key(name, by)
    Rails.cache.write(key, 0, expires_in: WINDOW, unless_exist: true)
    Rails.cache.increment(key, 1, expires_in: WINDOW)
  end

  def api_rate_count(name, by)
    Rails.cache.read(api_rate_key(name, by)).to_i
  end

  def api_rate_key(name, by)
    [ "api", name, by ].join(":")
  end
end
