module Api
  class BaseController < ActionController::API
    include RequestContext
    include RateLimits
    include Api::Authentication
    include Api::Locale

    wrap_parameters false

    MAX_PAYLOAD = 8.megabytes

    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
    rescue_from ActionController::ParameterMissing, with: :render_parameter_missing
    rescue_from SQLite3::BusyException, with: :render_unavailable
    rescue_from ActiveRecord::StatementInvalid, with: :render_unavailable_if_locked

    before_action :reject_oversized_payload
    before_action :require_json_on_write
    before_action :isolate_from_cookie_session
    before_action :reject_mixed_authorization
    before_action :authenticate_api!
    before_action :reject_without_api_permission!

    private
    def request_source = "api"

    def reject_oversized_payload
      return unless request.post? || request.patch?
      return if request.content_length.to_i <= MAX_PAYLOAD

      render_content_too_large
    end

    def require_json_on_write
      return unless request.post? || request.patch?
      return if request.media_type == "application/json"

      render_unsupported_media_type
    end

    def render_data(payload, status: :ok, meta: nil)
      body = { data: payload }
      body[:meta] = meta if meta
      render json: body, status: status
    end

    def render_api_error(status:, code:, messages:, fields: nil)
      error = {
        status: Rack::Utils.status_code(status),
        code: code,
        messages: Array(messages)
      }
      error[:fields] = fields if fields.present?
      render json: { error: error }, status: status
    end

    def render_unauthorized(messages = I18n.t("api.errors.unauthorized"))
      authenticate = www_authenticate
      response.set_header("WWW-Authenticate", authenticate) if authenticate
      render_api_error(status: :unauthorized, code: "unauthorized", messages: messages)
    end

    def render_forbidden
      audit_denied_write
      render_api_error(status: :forbidden, code: "forbidden", messages: I18n.t("api.errors.forbidden"))
    end

    # Only a refused write: a refused read says nothing a log line does not.
    def audit_denied_write
      return unless request.post? || request.patch? || request.put? || request.delete?

      audit_authentication("request.denied", outcome: "denied", metadata: { method: request.request_method, path: request.path })
    end

    def render_not_found
      render_api_error(status: :not_found, code: "not_found", messages: I18n.t("api.errors.not_found"))
    end

    def render_parameter_missing
      render_api_error(status: :unprocessable_content, code: "validation", messages: I18n.t("api.errors.validation"))
    end

    def render_validation(record)
      render_api_error(
        status: :unprocessable_content,
        code: "validation",
        messages: record.errors.full_messages,
        fields: record.errors.messages.transform_keys(&:to_s)
      )
    end

    def render_rate_limited
      response.set_header("Retry-After", RateLimits::WINDOW.to_i.to_s)
      render_api_error(status: :too_many_requests, code: "rate_limited", messages: I18n.t("api.errors.rate_limited"))
    end

    def render_content_too_large
      render_api_error(status: :content_too_large, code: "payload_too_large", messages: I18n.t("api.errors.payload_too_large"))
    end

    def render_unsupported_media_type
      render_api_error(status: :unsupported_media_type, code: "unsupported_media_type", messages: I18n.t("api.errors.unsupported_media_type"))
    end

    def render_unavailable
      response.set_header("Retry-After", "3")
      render_api_error(status: :service_unavailable, code: "unavailable", messages: I18n.t("api.errors.unavailable"))
    end

    def render_unavailable_if_locked(error)
      raise unless /busy|locked/i.match?(error.message)

      render_unavailable
    end

    def render_model_failure(record)
      if conflict_errors?(record)
        render_api_error(
          status: :conflict,
          code: "conflict",
          messages: record.errors.full_messages,
          fields: record.errors.messages.transform_keys(&:to_s)
        )
      else
        render_validation(record)
      end
    end

    def paginated(scope)
      page = integer_query(:page, default: 1)
      per_page = integer_query(:per_page, default: 25)
      if page.nil? || per_page.nil? || page < 1 || per_page < 1 || per_page > 100
        render_api_error(status: :unprocessable_content, code: "validation", messages: I18n.t("api.errors.validation"))
        return
      end

      total = scope.except(:select, :includes, :preload, :eager_load, :order, :limit, :offset).count
      [ scope.offset((page - 1) * per_page).limit(per_page), { page: page, per_page: per_page, total: total } ]
    end

    def integer_query(name, default:)
      raw = params[name]
      return default if raw.blank?

      Integer(raw, exception: false)
    end

    def require_data
      data = params.require(:data)
      raise ActionController::ParameterMissing, "data" unless data.is_a?(ActionController::Parameters)

      data
    end

    def conflict_errors?(record)
      record.errors.of_kind?(:base, :restrict_dependent) ||
        record.errors.details.any? { |_, items| items.any? { |item| item[:error] == :taken } }
    end

    def www_authenticate
      return if request.authorization.blank?

      schemes = []
      schemes << 'Bearer realm="conectar"' if access_settings.jwt_enabled
      schemes << 'Basic realm="conectar"' if access_settings.basic_enabled
      schemes.join(", ").presence
    end
  end
end
