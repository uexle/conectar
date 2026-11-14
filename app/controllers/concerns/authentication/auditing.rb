# Eventos de segurança de autenticação: sempre best-effort (`strict: false`), nunca mudam a resposta
# nem o tempo do fluxo. A superfície escolhe a trilha (`audit_trail`: o overlay do portal e do admin
# usa a da plataforma, o do tenant e o da API a do tenant). Nunca entram `session_token`, JWT,
# header `Authorization`, senha nem código: só ids e a impressão (HMAC) do que foi tentado.
module Authentication::Auditing
  extend ActiveSupport::Concern

  private
  def audit_trail
    raise NotImplementedError, "#{self.class} must define #audit_trail"
  end

  def audit_authentication(action, outcome: "success", **options)
    Audit::Recorder.record(trail: audit_trail, action:, outcome:, strict: false, **options)
  end

  # Sessões encerradas pela própria conta (Conta → Sessões, ou ao conectar e desconectar um provedor):
  # um `session.revoked` com os ids, só se alguma acabou.
  def audit_revoked_sessions(sessions)
    return if sessions.empty?

    audit_authentication("session.revoked", auditable: audit_trail.current_actor, metadata: { count: sessions.size, session_ids: sessions.map(&:id) })
  end

  # Falha de login ou de token. Com conta, o registro auditado é ela; sem conta, só a impressão do
  # e-mail tentado (nunca o texto). Repetidas na janela viram poucos eventos (Audit::Burst).
  def audit_failed_attempt(action, email: nil, user: nil, metadata: {})
    target = user ? "user:#{user.id}" : (email.nil? ? "none" : Audit::Fingerprint.of(email))
    metadata = metadata.merge(email_hmac: target) if user.nil? && email
    Audit::Burst.record(trail: audit_trail, action:, key: [ request.remote_ip, target ], outcome: "failure",
      auditable: user, actor: nil, metadata:)
  end
end
