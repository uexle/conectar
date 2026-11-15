# Grava uma ação auditada. Um registro próprio por persistência (`Platform::AuditEvent` no plano
# de controle; o do tenant vive no SQLite do tenant), nunca uma tabela compartilhada: o destino é
# sempre explícito em `trail:`, a classe que inclui `Audit::Trail`. Não é log de aplicação
# (stdout) nem substitui o registro de e-mails.
class Audit::Recorder
  # Segredos que nunca chegam ao diff. O e-mail fica de fora de propósito: é a identidade que se
  # audita (o filtro de log da aplicação o mascara, aqui seria perder o fato).
  SECRET_KEYS = [ :passw, :_digest, :secret, :token, :authorization, :crypt, :salt, :certificate, :otp, :_key, /\Acode(_digest)?\z/ ].freeze

  # `strict: true` (mudança de dado): o insert acontece na transação do chamador, e se falhar a
  # mudança reverte. `strict: false` (autenticação): falha vira `Rails.error.report` e nunca
  # levanta. `actor: :current` resolve o ator pela trilha (`trail.current_actor`). `extra` são
  # colunas que só aquela trilha tem (`organization_id` no plano de controle). `anonymous: true`
  # guarda o ator só por tipo e id, sem copiar nome nem e-mail para o rótulo (eventos de registro).
  def self.record(trail:, action:, outcome: "success", auditable: nil, actor: :current, diff: nil, metadata: nil, extra: {}, strict: true, anonymous: false)
    raise ArgumentError, "#{trail.inspect} is not an audit trail" unless trail.is_a?(Class) && trail.include?(Audit::Trail)

    actor = trail.current_actor if actor == :current
    actor_label = actor ? (actor.audit_label unless anonymous) : "system"

    begin
      trail.create!(
        **extra, action:, outcome:,
        source: Current.source || "system", request_id: Current.request_id, ip_address: Current.ip_address,
        actor_type: actor&.class&.name, actor_id: actor&.id, actor_label:,
        auditable_type: auditable&.class&.name, auditable_id: auditable&.id, auditable_label: auditable&.audit_label,
        diff: filter(diff), metadata: filter(metadata)
      )
    rescue StandardError => error
      raise if strict

      Rails.error.report(error, handled: true, context: { audit: action })
      nil
    end
  end

  def self.filter(values)
    return if values.blank?

    ActiveSupport::ParameterFilter.new(SECRET_KEYS).filter(values.as_json)
  end
  private_class_method :filter
end
