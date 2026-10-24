module Api::Authentication
  extend ActiveSupport::Concern

  include Authentication::Auditing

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
    return render_unauthorized unless access_settings.jwt_enabled
    return render_rate_limited if rate_limit_reached?(:api_jwt_invalid, by: request.remote_ip)

    user = Access::Token.verify(bearer_token)
    unless user
      hit_rate_limit!(:api_jwt_invalid, by: request.remote_ip)
      audit_failed_attempt("token.failed", metadata: { kind: :jwt })
      return render_unauthorized
    end

    accept_api_user(user, limit: :api_jwt_valid)
  end

  def authenticate_basic
    return render_unauthorized unless access_settings.basic_enabled
    return render_rate_limited if rate_limit_reached?(:api_basic_fail, by: request.remote_ip)

    email, password = basic_credentials
    user = Organizations::User.authenticate_by(email:, password:)
    unless user
      hit_rate_limit!(:api_basic_fail, by: request.remote_ip)
      audit_failed_attempt("token.failed", email:, user: Organizations::User.find_by(email:), metadata: { kind: :basic })
      return render_unauthorized
    end

    accept_api_user(user, limit: :api_basic_ok)
  end

  def accept_api_user(user, limit:)
    return render_rate_limited if hit_rate_limit!(limit, by: user.id)

    Current.api_user = user
    apply_user_locale
  end

  def access_settings
    @access_settings ||= Organizations::Setting[:access]
  end

  def bearer_token
    request.authorization.to_s[/\ABearer (.+)\z/i, 1]
  end

  def basic_credentials
    return unless request.authorization.to_s.match?(/\ABasic /i)

    ActionController::HttpAuthentication::Basic.user_name_and_password(request)
  end
end
