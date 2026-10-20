# Create/update/destroy de um model viram eventos, na mesma transação da mudança. Só para mudança
# de uma linha: operações que apagam e recriam várias (`replace_permissions!`…) gravam um evento
# com o conjunto, não um por linha.
#
# Quais campos entram no diff, como na gem `audited`:
#
#   audited store: :platform                          # todos, menos created_at/updated_at
#   audited store: :platform, only: %w[ name slug ]   # só estes
#   audited store: :platform, except: %w[ locale ]    # todos, menos estes
#
# `only` e `except` juntos: primeiro `only`, depois `except`. Um update sem campo auditado
# alterado não gera evento. Segredos (`*_digest`, token…) nunca saem em claro, ver Audit::Recorder.
module Audit::Auditable
  extend ActiveSupport::Concern

  TIMESTAMPS = %w[ created_at updated_at ].freeze

  included do
    class_attribute :audit_store, instance_accessor: false
    class_attribute :audit_only, instance_accessor: false
    class_attribute :audit_except, instance_accessor: false, default: [].freeze

    after_create { audit_record("created", audit_diff(saved_changes)) }
    after_update { audit_update }
    after_destroy { audit_record("destroyed", audit_diff(attributes.transform_values { |value| [ value, nil ] })) }
  end

  class_methods do
    def audited(store:, only: nil, except: [])
      self.audit_store = store
      self.audit_only = only && Array(only).map(&:to_s).freeze
      self.audit_except = Array(except).map(&:to_s).freeze
    end

    # Nome de campo errado em `only`/`except` auditaria nada em silêncio: falha no primeiro uso
    # (o schema só se pode pedir então; um model de tenant não o tem ao carregar a classe).
    def audit_check_fields!
      return if @audit_fields_checked

      unknown = (Array(audit_only) + audit_except) - attribute_names
      raise ArgumentError, "#{name} audits unknown fields: #{unknown.join(", ")}" if unknown.any?

      @audit_fields_checked = true
    end
  end

  # Texto do ator ou do registro auditado no momento do evento.
  def audit_label
    respond_to?(:name) ? name : "#{self.class.name} ##{id}"
  end

  private
  def audit_update
    diff = audit_diff(saved_changes)
    audit_record(audit_update_action(diff), diff) if diff.any?
  end

  def audit_update_action(_diff) = "updated"
  def audit_organization_id = nil

  def audit_diff(changes)
    self.class.audit_check_fields!
    changes = changes.slice(*self.class.audit_only) if self.class.audit_only
    changes.except(*TIMESTAMPS, *self.class.audit_except)
  end

  def audit_record(action, diff)
    Audit::Recorder.record(
      store: self.class.audit_store, action: "#{self.class.name.demodulize.underscore}.#{action}",
      auditable: self, diff:, organization_id: audit_organization_id
    )
  end

  # Um evento com o conjunto antes/depois (`{added:, removed:}`), nada se nada mudou. `labels`
  # traduz ids em texto legível.
  def audit_replacement(action, before, after, actor:, labels: nil)
    added = after - before
    removed = before - after
    return if added.empty? && removed.empty?

    name = ->(value) { labels ? labels.fetch(value, value) : value }
    Audit::Recorder.record(
      store: self.class.audit_store, action:, actor:, auditable: self,
      diff: { added: added.map(&name), removed: removed.map(&name) }.reject { |_side, values| values.empty? },
      organization_id: audit_organization_id
    )
  end
end
