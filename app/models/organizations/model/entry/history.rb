# O histórico do registro (ADR 0005, revisão da onda 6): cada escrita efetiva grava um evento
# `record.*` na trilha do tenant, na mesma transação, e se o evento falha a escrita reverte. O ator
# vem de quem escreve (na API não há `Current.organizations_user`) e fica só por tipo e id. Valores
# entram só dos campos com "Guardar valores no histórico"; dos demais, só que mudaram.
#
# Vínculos (N:1/1:1, N:N, linha auxiliar) entram em `diff["links"]` dos dois registros participantes,
# uma entrada por outra ponta e mudança, só com ids. Um auxiliar N:N não tem histórico próprio: o que
# acontece com a linha vai para as pontas. Os eventos de uma operação (uma escrita ou um lote) se
# juntam por registro e saem no fim dela: um evento por registro.
module Organizations::Model::Entry::History
  extend ActiveSupport::Concern

  STATES = { "discarded" => %w[ active discarded ], "restored" => %w[ discarded active ] }.freeze
  # A ordem das entradas da mesma ponta: numa troca, a saída antes da entrada.
  LINK_CHANGES = %w[ removed added discarded restored updated ].freeze
  LINK_KEYS = %w[ model_id attribute target_model_id target_id change ].freeze

  class_methods do
    # As duas pontas de um auxiliar N:N: a coluna, o modelo e o atributo N:N (modelo que o declara e
    # identifier) pelo qual cada ponta vê a outra. Vazio fora de auxiliar ou com pontas incompletas.
    def junction_sides
      return [] unless schema_junction

      @junction_sides ||= begin
        junction = Organizations::Model.includes(:model_attributes, :junction_links).find_by(id: schema_model_id)
        endpoints = junction&.junction_endpoints.to_a
        links = junction&.junction_links.to_a.select(&:n_to_n?)
        sides = endpoints.filter_map do |endpoint|
          declared = links.find { |link| link.model_id == endpoint.related_model_id } || links.min_by(&:id)
          next unless declared

          { column: endpoint.column_name, model_id: endpoint.related_model_id, declared_in: declared.model_id, attribute: declared.identifier }
        end
        sides.size == 2 ? sides : []
      end
    end
  end

  # Uma operação: o que o bloco grava se junta por registro e sai no fim, ainda na transação de quem
  # chama. Dentro de outra operação, junta-se a ela. Saída por exceção (inclusive `Rollback`) não grava.
  def self.operation
    return yield if pending

    begin
      batch = self.pending = {}
      result = yield
      self.pending = nil
      flush(batch)
      result
    ensure
      self.pending = nil
    end
  end

  def self.pending = ActiveSupport::IsolatedExecutionState[:organizations_record_history]

  def self.pending=(batch)
    ActiveSupport::IsolatedExecutionState[:organizations_record_history] = batch
  end

  # Uma mudança de vínculo, gravada nas duas pontas. Cada lado: `model_id` e `id` do registro, e o
  # atributo (`declared_in`, `attribute`) pelo qual ele vê o outro.
  def self.note_link(change, one, other, actor:, details: {})
    [ [ one, other ], [ other, one ] ].each do |this, that|
      link = { "model_id" => this[:declared_in], "attribute" => this[:attribute], "target_model_id" => that[:model_id], "target_id" => that[:id], "change" => change }
      entry_for(this[:model_id], this[:id], actor:)[:links] << link.merge(details)
    end
  end

  def self.entry_for(model_id, id, actor:)
    batch = pending or raise ArgumentError, "record history outside an operation"
    batch[[ model_id, id ]] ||= { actor:, links: [] }
  end

  # Um evento por registro. A ponta que já não existe (purgada) não recebe; o dono de cada outra
  # ponta é o de agora, no fim da operação.
  def self.flush(batch)
    records = load_records(batch.keys + batch.values.flat_map { |entry| entry[:links].map { |link| link.values_at("target_model_id", "target_id") } })
    batch.each do |key, entry|
      record = entry[:record] || records[key]
      next unless record

      links = entry[:links].uniq.map { |link| with_owner(link, records) }
      links.sort_by! { |link| [ *link.values_at("model_id", "attribute", "target_model_id", "target_id"), LINK_CHANGES.index(link["change"]) ] }
      next if entry[:action].nil? && links.empty?

      diff = entry[:diff] || { "changed" => [] }
      diff = diff.merge("links" => links) if links.any?
      record.send(:record_event, entry[:action] || "updated", actor: entry[:actor], diff:)
    end
  end

  def self.load_records(refs)
    refs.uniq.group_by(&:first).each_with_object({}) do |(model_id, pairs), found|
      model = Organizations::Model.find_by(id: model_id)
      next unless model&.live? && model.physical_table_name.present?

      Organizations::Model::Entry.for(model).with_discarded.where(id: pairs.map(&:last)).each { |record| found[[ model_id, record.id ]] = record }
    end
  end

  def self.with_owner(link, records)
    target = records[link.values_at("target_model_id", "target_id")]
    owner = { "owner_id" => target.owned_by_id } if target&.has_attribute?(:owned_by_id)
    link.slice(*LINK_KEYS).merge(owner.to_h, link.except(*LINK_KEYS))
  end

  private_class_method :entry_for, :flush, :load_records, :with_owner

  # Rótulo técnico: o modelo e o id, nunca um valor de campo.
  def audit_label = "#{self.class.schema_identifier} #{id}"

  # Esta linha auxiliar (criada, removida, à lixeira ou de volta) nas duas pontas, pelos valores de agora.
  def record_link(change, actor:, details: {})
    note_junction(change, self.class.junction_sides.map { |side| read_attribute(side[:column]) }, actor:, details:)
  end

  private
  # Uma escrita do registro: a transação e a operação do histórico. Se o bloco devolve falso, nada fica.
  def write_with_history
    done = false
    self.class.transaction do
      Organizations::Model::Entry::History.operation do
        done = yield
        raise ActiveRecord::Rollback unless done
      end
    end
    done
  end

  # Criação e edição: `changes` é o `saved_changes` do save e `files` os anexos trocados. Uma edição
  # sem campo mudado não grava evento próprio; uma FK (vínculo) não conta como campo, entra em `links`.
  def record_change(created:, changes:, files:, actor:)
    return record_junction_change(created:, changes:, files:, actor:) if self.class.schema_junction

    changed = changed_rules(ordered_rules.reject { |rule| rule[:kind] == "relation" }, changes, files)
    note_event(created ? "created" : "updated", change_details(changed, changes, empty: true), actor:) if changed.any? || created
    record_relation_links(changes, actor:)
  end

  # À lixeira e de volta: a marca e o evento na mesma transação. Num auxiliar, vai para as pontas.
  def change_state(action, discarded_at, actor:)
    write_with_history do
      update_columns(discarded_at:)
      if self.class.schema_junction
        record_link(action, actor:)
      else
        note_event(action, { "state" => STATES.fetch(action) }, actor:)
      end
      true
    end
    broadcast_grid_refresh
    true
  end

  def note_event(action, diff, actor:)
    entry = Organizations::Model::Entry::History.send(:entry_for, self.class.schema_model_id, id, actor:)
    entry.merge!(record: self, action:, diff:)
  end

  # Troca de alvo de N:1/1:1: sai o anterior, entra o novo, nas duas pontas.
  def record_relation_links(changes, actor:)
    model_id = self.class.schema_model_id
    self.class.catalog_rules.each do |rule|
      next unless rule[:kind] == "relation" && changes.key?(rule[:column])

      this = { model_id:, id:, declared_in: model_id, attribute: rule[:identifier] }
      [ "removed", "added" ].zip(changes[rule[:column]]).each do |change, target|
        next if target.blank?

        Organizations::Model::Entry::History.note_link(change, this, this.merge(model_id: rule[:related_model_id], id: target.to_i), actor:)
      end
    end
  end

  # A linha auxiliar com extras: criada, ponta trocada (sai do par anterior, entra no novo) ou extra editado.
  def record_junction_change(created:, changes:, files:, actor:)
    columns = self.class.junction_sides.map { |side| side[:column] }
    return if columns.empty?

    extras = changed_rules(ordered_rules.reject { |rule| columns.include?(rule[:column]) }, changes, files, relations: true)
    details = change_details(extras, changes)
    before = columns.map { |column| changes.key?(column) ? changes[column].first : read_attribute(column) }
    after = columns.map { |column| read_attribute(column) }
    if created
      note_junction("added", after, actor:, details:)
    elsif before != after
      note_junction("removed", before, actor:)
      note_junction("added", after, actor:, details:)
    elsif details.any?
      note_junction("updated", after, actor:, details:)
    end
  end

  def note_junction(change, ids, actor:, details: {})
    sides = self.class.junction_sides
    return if sides.empty? || ids.any?(&:blank?)

    one, other = sides.zip(ids).map { |side, id| side.merge(id: id.to_i) }
    Organizations::Model::Entry::History.note_link(change, one, other, actor:, details:)
  end

  def ordered_rules
    self.class.catalog_rules.each_with_index.sort_by { |rule, index| [ rule[:position].to_i, index ] }.map(&:first)
  end

  def changed_rules(rules, changes, files, relations: false)
    rules.select do |rule|
      case rule[:kind]
      when "file" then files.include?(rule[:identifier])
      when "relation" then relations && changes.key?(rule[:column])
      else changes.key?(rule[:column]) && !changes[rule[:column]].all? { |value| value.nil? || value == "" }
      end
    end
  end

  # `changed` e `values` (só dos campos marcados); vazios saem, salvo `empty:` (o evento próprio).
  def change_details(rules, changes, empty: false)
    details = {}
    details["changed"] = rules.map { |rule| rule[:identifier] } if rules.any? || empty
    values = rules.select { |rule| rule[:history_values] }.to_h { |rule| [ rule[:identifier], changes[rule[:column]] ] }
    details["values"] = values if values.any?
    details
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
