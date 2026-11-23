# Opcional → obrigatório num atributo já publicado. Sem vazios aplica direto; com vazios só passa se o
# atributo traz um valor de preenchimento (do pedido, nunca vira padrão). A contagem, o preenchimento
# e o `NOT NULL` correm na mesma transação da publicação, e o `preflight` roda de novo dentro dela:
# uma linha vazia gravada entre o clique e o job é apanhada ali.
class Organizations::Model::Publication::RequireAttribute < Organizations::Model::Publication::Operation
  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description
    return I18n.t("publication.operations.require_attribute", name: @attribute.name) if @attribute.backfill_value.blank?

    I18n.t("publication.operations.require_attribute_backfill", name: @attribute.name, value: @attribute.backfill_value)
  end

  # Só se houve preenchimento; o valor fica fora da trilha.
  def audit_entry = super.merge(attribute: @attribute.identifier, name: @attribute.name, backfill: fills_rows?)

  def preflight
    blanks = blank_rows.count
    return [] if blanks.zero?
    return [ block(:required_blanks_unfillable, blanks) ] unless @attribute.accepts_backfill?
    return [ block(:required_blanks, blanks) ] if @attribute.backfill_value.blank?
    return [ block(:backfill_unique, blanks) ] if @attribute.unique? && blanks > 1

    []
  end

  def apply!
    blank_rows.update_all(@attribute.column_name => @attribute.backfill_value) if @attribute.backfill_value.present?
    set_column_null(@attribute, null: false) if @attribute.persistable_column?
  end

  private
  def fills_rows? = @attribute.backfill_value.present? && blank_rows.exists?

  def block(code, rows) = { code:, count: 1, sample: [ "#{@attribute.name} (#{rows})" ] }

  # Vazio: NULL; texto e enumeração também `''`; boolean só NULL (`false` é um valor); arquivo sem anexo.
  def blank_rows
    return rows_without_attachment if @attribute.kind == "file"

    column = @attribute.column_name
    blank = Organizations::AttributeKind.fetch(@attribute.kind).blank_string? ? [ nil, "" ] : nil
    entries.where(column => blank)
  end

  # Os anexos moram no banco do plano de controle, não no do tenant: dois bancos, duas consultas.
  def rows_without_attachment
    klass = entries
    attached = ActiveStorage::Attachment.where(record_type: klass.name, name: @attribute.identifier).select(:record_id).distinct.pluck(:record_id)
    klass.where.not(id: attached)
  end
end
