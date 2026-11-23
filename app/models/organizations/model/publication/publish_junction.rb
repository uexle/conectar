# A tabela de junção de uma relação N:N publica junto com o modelo que a define.
class Organizations::Model::Publication::PublishJunction < Organizations::Model::Publication::Operation
  def description = I18n.t("publication.operations.publish_junction", name: @model.name)

  def audit_entry = super.merge(model: @model.identifier, name: @model.name)

  def preflight = Organizations::Model::Publication.new(@model).blocks

  def apply!
    Organizations::Model::Publication.new(@model).apply!
    now = Time.current
    @model.model_attributes.each { |attribute| attribute.mark_applied!(now) if attribute.unpublished? }
    @model.update_columns(
      publication_status: "published",
      published_at: @model.published_at || now,
      physical_table_name: @model.assigned_table_name,
      publication_error: nil
    )
    @model.broadcast_publication
  end
end
