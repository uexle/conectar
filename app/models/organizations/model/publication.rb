# A publicação de um modelo: compara o que está desejado com o que está na tabela e compõe a lista de
# operações para o igualar (`operations`). Cada operação diz se pode correr; os bloqueios juntos são
# o `preflight` da publicação, que corre no clique (sem enfileirar) e de novo dentro da transação
# do job, que não confia no resultado do pedido.
class Organizations::Model::Publication
  def initialize(model)
    @model = model
  end

  # `{ code:, count:, sample: }` por motivo, vazio se pode publicar.
  def blocks
    plan_limit_blocks + operations.flat_map(&:preflight).group_by { |block| block[:code] }.map { |code, group| merge(code, group) }
  end

  def valid?
    blocks.empty?
  end

  def error_message
    blocks.map { |block| self.class.message_for(block) }.to_sentence
  end

  def operations
    @operations ||= build_operations
  end

  def apply!
    raise ArgumentError, error_message unless valid?

    operations.each(&:apply!)
  end

  def self.message_for(block)
    I18n.t("publication.blocks.#{block[:code]}", count: block[:count], records: block[:records], sample: block[:sample].to_sentence)
  end

  private
  def plan_limit_blocks
    return [] if @model.published_at.present? || @model.junction?
    return [] unless @model.over_plan_limit?

    [ { code: :plan_limit, count: 1, sample: [] } ]
  end

  def build_operations
    operations = removed_keys.map { |key| DropUniqueKey.new(@model, key) }
    if @model.physical_table_name.blank?
      operations << CreateTable.new(@model, persistable_pending)
    else
      persistable_pending.each { |attribute| operations << AddColumn.new(@model, attribute) }
      pending_files.each { |attribute| operations << AddFile.new(@model, attribute) }
      relaxed_attributes.each { |attribute| operations.concat(relaxations_for(attribute)) }
      tightened_attributes.each { |attribute| operations << RequireAttribute.new(@model, attribute) }
      uniqueness_tightened.each { |attribute| operations << CreateUniqueIndex.new(@model, attribute) }
    end
    operations << AddOwnerColumn.new(@model) if @model.owned_column_pending?
    pending_junctions.each { |junction| operations << PublishJunction.new(junction) }
    created_keys.each { |key| operations << CreateUniqueKey.new(@model, key) }
    operations
  end

  def removed_keys
    unique_keys.select { |key| key.applied? && key.removal_pending? }
  end

  def created_keys
    unique_keys.reject { |key| key.applied? || key.removal_pending? }
  end

  def merge(code, group)
    merged = { code:, count: group.sum { |block| block[:count] }, sample: group.flat_map { |block| block[:sample] } }
    merged[:records] = group.sum { |block| block[:records] } if group.any? { |block| block.key?(:records) }
    merged
  end

  def pending_junctions
    ids = pending.select(&:n_to_n?).map(&:junction_model_id).compact.uniq
    Organizations::Model.includes(:junction_links, :model_attributes).where(id: ids).reject do |junction|
      junction.physical_table_name.present? && !junction.unpublished_changes?
    end
  end

  # Só afrouxa: o que o instantâneo diz estar apertado e o desejado já não pede.
  def relaxed_attributes
    @model.model_attributes.select { |attribute| attribute.persisted? && attribute.applied? && attribute.persistable_column? && attribute.shape_pending? }
  end

  # Aperta a unicidade: aplicado sem índice único que o editor já pede único (ou 1:1).
  def uniqueness_tightened
    @model.model_attributes.select do |attribute|
      attribute.persisted? && attribute.applied? && attribute.persistable_column? && attribute.shape_pending? &&
        !attribute.applied_unique? && attribute.unique?
    end
  end

  # Só aperta o obrigatório: opcional aplicado que o editor já pede obrigatório.
  def tightened_attributes
    @model.model_attributes.select do |attribute|
      attribute.persisted? && attribute.applied? && attribute.shape_pending? && !attribute.applied_required? && attribute.required?
    end
  end

  def pending_files
    pending.select { |attribute| attribute.kind == "file" && !attribute.applied? }
  end

  def relaxations_for(attribute)
    operations = []
    operations << DropNotNull.new(@model, attribute) if attribute.applied_required? && !attribute.required?
    operations << DropUniqueIndex.new(@model, attribute) if attribute.applied_unique? && !attribute.unique?
    operations
  end

  def persistable_pending
    pending.select(&:persistable_column?).reject(&:applied?)
  end

  def unique_keys
    @unique_keys ||= @model.unique_key_records.to_a
  end

  def pending
    @model.model_attributes.select(&:unpublished?)
  end
end
