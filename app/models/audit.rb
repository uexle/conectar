# Trilho de auditoria: quem fez o quê, quando e com que resultado. Um registro próprio por
# persistência (`Platform::AuditEvent` no plano de controle; o do tenant vive no SQLite do
# tenant), nunca uma tabela compartilhada. O destino é sempre explícito em `store:`.
#
# Não é log de aplicação (stdout) nem substitui o registro de e-mails.
module Audit
  STORES = { platform: "Platform::AuditEvent" }.freeze

  # Segredos que nunca chegam ao diff. O e-mail fica de fora de propósito: é a identidade
  # que se audita (o filtro de log da aplicação o mascara, aqui seria perder o fato).
  SECRET_KEYS = [ :passw, :_digest, :secret, :token, :authorization, :crypt, :salt, :certificate, :otp, :_key, /\Acode(_digest)?\z/ ].freeze

  # Ações conhecidas, para os rótulos do filtro e da listagem (I18n `listings.catalogs`).
  ACTIONS = %w[
    user.created user.updated user.destroyed
    group.created group.updated group.destroyed group.members_changed group.roles_changed
    role.created role.updated role.destroyed role.permissions_replaced
    organization.created organization.updated organization.status_changed organization.plan_changed organization.destroyed
  ].freeze

  class << self
    # `strict: true` (mudança de dado): o insert acontece na transação do chamador, e se falhar
    # a mudança reverte. `strict: false` (autenticação): falha vira `Rails.error.report` e nunca
    # levanta. `actor: :current` resolve o ator do contexto do store.
    def record(store:, action:, outcome: "success", subject: nil, actor: :current, diff: nil, metadata: nil, organization_id: nil, strict: true)
      event_class = event_class_for(store)
      actor = event_class.current_actor if actor == :current
      event_class.create!(
        action:, outcome:, organization_id:,
        source: Current.source || "system", request_id: Current.request_id, ip_address: Current.ip_address,
        actor_type: actor&.class&.name, actor_id: actor&.id, actor_label: actor ? label_for(actor) : "system",
        subject_type: subject&.class&.name, subject_id: subject&.id, subject_label: subject && label_for(subject),
        diff: filter(diff), metadata: filter(metadata)
      )
    rescue StandardError => error
      raise if strict

      Rails.error.report(error, handled: true, context: { audit: action })
      nil
    end

    def filter(values)
      return if values.blank?

      ActiveSupport::ParameterFilter.new(SECRET_KEYS).filter(values.as_json)
    end

    private
    def event_class_for(store)
      STORES.fetch(store) { raise ArgumentError, "unknown audit store #{store.inspect}" }.constantize
    end

    def label_for(record)
      record.respond_to?(:audit_label) ? record.audit_label : "#{record.class.name} ##{record.id}"
    end
  end
end
