# Grava uma ação auditada. Um registro próprio por persistência (`Platform::AuditEvent` no plano
# de controle; o do tenant vive no SQLite do tenant), nunca uma tabela compartilhada: o destino é
# sempre explícito em `store:`. Não é log de aplicação (stdout) nem substitui o registro de e-mails.
class Audit::Recorder
  STORES = {
    platform: { event: "Platform::AuditEvent", actor: -> { Current.platform_user } }
  }.freeze

  # Segredos que nunca chegam ao diff. O e-mail fica de fora de propósito: é a identidade que se
  # audita (o filtro de log da aplicação o mascara, aqui seria perder o fato).
  SECRET_KEYS = [ :passw, :_digest, :secret, :token, :authorization, :crypt, :salt, :certificate, :otp, :_key, /\Acode(_digest)?\z/ ].freeze

  # `strict: true` (mudança de dado): o insert acontece na transação do chamador, e se falhar a
  # mudança reverte. `strict: false` (autenticação): falha vira `Rails.error.report` e nunca
  # levanta. `actor: :current` resolve o ator do contexto do store.
  def self.record(store:, action:, outcome: "success", auditable: nil, actor: :current, diff: nil, metadata: nil, organization_id: nil, strict: true)
    config = STORES.fetch(store) { raise ArgumentError, "unknown audit store #{store.inspect}" }
    actor = config[:actor].call if actor == :current

    begin
      config[:event].constantize.create!(
        action:, outcome:, organization_id:,
        source: Current.source || "system", request_id: Current.request_id, ip_address: Current.ip_address,
        actor_type: actor&.class&.name, actor_id: actor&.id, actor_label: actor ? actor.audit_label : "system",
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
