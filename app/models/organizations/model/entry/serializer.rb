# O corpo JSON de um registro gerado (contrato da API em behavior.md § API gerada). A URL do arquivo
# precisa do host do tenant do pedido: quem chama passa `url_options` (host, porta, protocolo), e
# o serializer nunca lê `request`.
class Organizations::Model::Entry::Serializer
  def initialize(entry_class, url_options:)
    @entry_class = entry_class
    @url_options = url_options
  end

  def record(record)
    serialize(record) { |rule| record.linked_ids(rule) }
  end

  # Os ids N:N da página saem numa consulta por relação, não uma por registro.
  def collection(records)
    links = linked_ids_by_record(records)
    records.map { |record| serialize(record) { |rule| links[rule[:identifier]][record.id] } }
  end

  private
  attr_reader :entry_class, :url_options

  def serialize(record)
    data = {
      "id" => record.id,
      "created_at" => record.created_at.utc.iso8601,
      "updated_at" => record.updated_at.utc.iso8601
    }
    entry_class.catalog_rules.each do |rule|
      data.merge!(Organizations::AttributeKind.fetch(rule[:kind]).serialize(record, rule, url_options:))
    end
    data["owned_by_id"] = record.owned_by_id if record.has_attribute?(:owned_by_id)
    entry_class.link_rules.each do |rule|
      data["#{rule[:identifier]}_ids"] = yield(rule)
    end
    data
  end

  # Os modelos de junção carregam juntos; cada relação custa só a leitura da sua junção.
  def linked_ids_by_record(records)
    map = Hash.new { |idents, ident| idents[ident] = Hash.new { |rows, id| rows[id] = [] } }
    return map if records.empty? || entry_class.link_rules.empty?

    junctions = Organizations::Model.includes(:model_attributes, :junction_links)
      .where(id: entry_class.link_rules.map { |rule| rule[:junction_model_id] }).index_by(&:id)
    entry_class.link_rules.each do |rule|
      junction = junctions[rule[:junction_model_id]]
      next unless junction&.live?

      this_col, other_col = entry_class.junction_columns(rule, junction)
      next unless this_col

      Organizations::Model::Entry.for(junction)
        .where(this_col => records.map(&:id))
        .pluck(this_col, other_col)
        .each { |record_id, other_id| map[rule[:identifier]][record_id] << other_id }
    end
    map
  end
end
