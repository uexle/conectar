# Obrigatório → opcional numa coluna já publicada. Nenhuma linha muda: só a restrição sai.
class Organizations::Model::Publication::DropNotNull < Organizations::Model::Publication::Operation
  def initialize(model, attribute)
    super(model)
    @attribute = attribute
  end

  def description = I18n.t("publication.operations.drop_not_null", name: @attribute.name)

  def audit_entry = super.merge(attribute: @attribute.identifier, name: @attribute.name)

  def apply!
    set_column_null(@attribute, null: true)
  end
end
