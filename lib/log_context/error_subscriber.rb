# Destino das falhas relatadas com `Rails.error.report`: uma linha `key=value`, sem
# backtrace completo (5 frames, em debug) e sem e-mail nem segredo na mensagem.
class LogContext::ErrorSubscriber
  MESSAGE_LIMIT = 300
  BACKTRACE_FRAMES = 5
  LEVELS = { warning: :warn, info: :info }.freeze

  def report(error, handled:, severity:, context:, source: nil)
    logger = Rails.logger
    fields = { class: error.class.name, handled:, severity:, source:, message: message(error) }
    fields.merge!(context_fields(context))
    logger.public_send(level(severity), "[error] #{fields.compact.map { |key, value| "#{key}=#{value.to_s.inspect}" }.join(" ")}")
    frames = Rails.backtrace_cleaner.clean(Array(error.backtrace)).first(BACKTRACE_FRAMES)
    logger.debug("[error] backtrace=#{frames.join(" | ")}") if frames.any?
  rescue StandardError
    nil
  end

  private
  def level(severity) = LEVELS.fetch(severity, :error)

  def message(error)
    SentMailLog.mask_emails(error.message).squish.truncate(MESSAGE_LIMIT)
  end

  def filter(hash)
    ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters).filter(hash)
  end

  def context_fields(context)
    fields = filter(context.to_h.symbolize_keys)
    tenant = Tenancy::Record.current_tenant
    fields[:tenant] ||= tenant if tenant
    fields
  end
end
