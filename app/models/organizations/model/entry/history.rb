# O histórico do registro (ADR 0005, revisão da onda 6): cada escrita efetiva grava um evento
# `record.*` na trilha do tenant, na mesma transação, e se o evento falha a escrita reverte. O ator
# vem de quem escreve (na API não há `Current.organizations_user`) e fica só por tipo e id. Valores
# entram só dos campos com "Guardar valores no histórico"; dos demais, só que mudaram. Vínculos
# ainda não entram, e um auxiliar N:N não tem histórico próprio.
module Organizations::Model::Entry::History
  extend ActiveSupport::Concern

  STATES = { "discarded" => %w[ active discarded ], "restored" => %w[ discarded active ] }.freeze

  # Rótulo técnico: o modelo e o id, nunca um valor de campo.
  def audit_label = "#{self.class.schema_identifier} #{id}"

  private
  # Criação e edição: `changes` é o `saved_changes` do save e `files` os anexos trocados. Uma edição
  # sem campo mudado não grava; uma FK (vínculo) não conta como campo.
  def record_change(created:, changes:, files:, actor:)
    rules = self.class.catalog_rules.each_with_index.sort_by { |rule, index| [ rule[:position].to_i, index ] }.map(&:first)
    changed = rules.select do |rule|
      case rule[:kind]
      when "file" then files.include?(rule[:identifier])
      when "relation" then false
      else changes.key?(rule[:column]) && !changes[rule[:column]].all? { |value| value.nil? || value == "" }
      end
    end
    return if changed.empty? && !created

    diff = { "changed" => changed.map { |rule| rule[:identifier] } }
    values = changed.select { |rule| rule[:history_values] }.to_h { |rule| [ rule[:identifier], changes[rule[:column]] ] }
    diff["values"] = values if values.any?
    record_event(created ? "created" : "updated", actor:, diff:)
  end

  # À lixeira e de volta: a marca e o evento na mesma transação.
  def change_state(action, discarded_at, actor:)
    self.class.transaction do
      update_columns(discarded_at:)
      record_event(action, actor:, diff: { "state" => STATES.fetch(action) })
    end
    broadcast_grid_refresh
    true
  end

  def record_event(action, actor:, diff:)
    return if self.class.schema_junction

    metadata = { "owned_by_id" => owned_by_id } if has_attribute?(:owned_by_id)
    Audit::Recorder.record(
      trail: Organizations::AuditEvent, action: "record.#{action}", auditable: self, actor:, diff:, metadata:, anonymous: true,
      extra: { project_id: self.class.schema_project_id, model_id: self.class.schema_model_id }
    )
  end
end
