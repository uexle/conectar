# Primeira publicação: a tabela com as colunas de uso, o dono, a marca da lixeira, os índices únicos
# e o par único de uma tabela de junção.
class Organizations::Model::Publication::CreateTable < Organizations::Model::Publication::Operation
  def initialize(model, attributes)
    super(model)
    @attributes = attributes
  end

  def description = I18n.t("publication.operations.create_table", count: @attributes.size)

  def audit_entry = super.merge(attributes: @attributes.map(&:identifier))

  def apply!
    connection.create_table(table_name) do |t|
      @attributes.each { |attribute| t.column attribute.column_name, column_type(attribute), null: !attribute.required? }
      t.integer :owned_by_id if @model.owned?
      t.datetime :discarded_at, index: true
      t.timestamps
    end
    add_owner_foreign_key if @model.owned?
    @attributes.each { |attribute| add_unique_index(attribute) }
    add_pair_unique_index
  end

  private
  def add_pair_unique_index
    return unless @model.junction_origin&.unique?

    columns = @model.junction_endpoints.map(&:column_name)
    return unless columns.size == 2

    connection.add_index(table_name, columns, unique: true)
  end
end
