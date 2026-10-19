# O ator só se conhece depois da autenticação, e o `TaggedLogging` guarda as tags já
# juntas: por isso o ator entra na mensagem, lido de `Current` no momento de formatar.
module LogContext::Formatter
  def call(severity, timestamp, progname, message)
    text = message.is_a?(String) ? message : message.inspect
    actor = LogContext.actor
    super(severity, timestamp, progname, actor ? "[actor=#{actor}] #{text}" : text)
  rescue StandardError
    super
  end
end
