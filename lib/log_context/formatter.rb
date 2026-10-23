# O ator só se conhece depois da autenticação, e o `TaggedLogging` guarda as tags já juntas:
# por isso o ator entra na mensagem, lido de `Current` no momento de formatar.
module LogContext::Formatter
  def self.install(logger)
    return unless logger.respond_to?(:formatter) && logger.formatter

    logger.formatter.extend(self) unless logger.formatter.is_a?(self)
  end

  # Ator da sessão ou do token da API, por id. Lê só a chave da sessão: carregar a associação
  # aqui logaria SQL e voltaria a este método. Sem sessão, nada.
  def self.actor
    api_user = Current.api_user
    return "organizations_user:#{api_user.id}" if api_user

    session = Current.session
    %w[ organizations_user platform_user ].each do |kind|
      id = session.try(:"#{kind}_id")
      return "#{kind}:#{id}" if id
    end
    nil
  end

  def call(severity, timestamp, progname, message)
    text = message.is_a?(String) ? message : message.inspect
    actor = LogContext::Formatter.actor
    super(severity, timestamp, progname, actor ? "[actor=#{actor}] #{text}" : text)
  rescue StandardError
    super
  end
end
