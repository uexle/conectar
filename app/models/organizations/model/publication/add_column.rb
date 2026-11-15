# Coluna nova numa tabela já publicada. Obrigatória exige valor para as linhas que já existem: com a
# tabela vazia nasce opcional e vira `NOT NULL`; com registros precisa de um valor padrão do tipo
# certo (a coluna nasce `NOT NULL DEFAULT valor` e as linhas ficam com ele).
class Organizations::Model::Publication::AddColumn < Organizations::Model::Publication::Operation
  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description = I18n.t("publication.operations.add_column", name: @attribute.name)

  def audit_entry = super.merge(attribute: @attribute.identifier, name: @attribute.name)

  def preflight
    return [] unless @attribute.required?

    rows = row_count
    return [] if rows.zero?
    return [ block(:required_new_unique, rows) ] if @attribute.unique?
    return [ block(:required_new_unfillable, rows) ] unless @attribute.accepts_default?
    return [ block(:required_new_needs_default, rows) ] if @attribute.default_value.blank?

    []
  end

  def apply!
    if @attribute.required? && row_count.positive?
      connection.add_column(table_name, @attribute.column_name, column_type(@attribute), null: false, default: @attribute.default_value)
    else
      connection.add_column(table_name, @attribute.column_name, column_type(@attribute))
      set_column_null(@attribute, null: false) if @attribute.required?
    end
    add_unique_index(@attribute)
  end

  private
  def row_count = @row_count ||= entries.count

  def block(code, rows) = { code:, count: 1, sample: [ "#{@attribute.name} (#{rows})" ] }
end
