# Create/update/destroy de um model viram eventos, na mesma transação da mudança. Só para
# mudança de uma linha: operações que apagam e recriam várias (`replace_permissions!`…)
# gravam um evento com o conjunto, não um por linha.
#
#   audited store: :platform, except: %w[ retry_available_at ]
module Audit::Auditable
  extend ActiveSupport::Concern

  IGNORED = %w[ created_at updated_at ].freeze

  included do
    class_attribute :audit_store, instance_accessor: false
    class_attribute :audit_except, instance_accessor: false, default: [].freeze

    after_create { audit_event("created", saved_changes) }
    after_update { audit_event(audit_update_action(audit_changes), audit_changes) if audit_changes.any? }
    after_destroy { audit_event("destroyed", attributes.transform_values { |value| [ value, nil ] }) }
  end

  class_methods do
    def audited(store:, except: [])
      self.audit_store = store
      self.audit_except = except.map(&:to_s).freeze
    end
  end

  # Texto do ator/sujeito no momento do evento.
  def audit_label
    respond_to?(:name) ? name : "#{self.class.name} ##{id}"
  end

  private
  def audit_changes
    saved_changes.except(*IGNORED, *self.class.audit_except)
  end

  def audit_update_action(_changes) = "updated"
  def audit_organization_id = nil

  # Um evento com o conjunto antes/depois (`{added:, removed:}`), nada se nada mudou. `labels`
  # traduz ids em texto legível.
  def audit_replacement(action, before, after, actor:, labels: nil)
    added = after - before
    removed = before - after
    return if added.empty? && removed.empty?

    name = ->(value) { labels ? labels.fetch(value, value) : value }
    Audit.record(
      store: self.class.audit_store, action:, actor:, subject: self,
      diff: { added: added.map(&name), removed: removed.map(&name) }.reject { |_side, values| values.empty? }, organization_id: audit_organization_id
    )
  end

  def audit_event(action, diff)
    Audit.record(
      store: self.class.audit_store, action: "#{self.class.name.demodulize.underscore}.#{action}",
      subject: self, diff: diff.except(*IGNORED, *self.class.audit_except), organization_id: audit_organization_id
    )
  end
end
