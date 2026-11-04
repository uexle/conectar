# O que a tela e a API de registros resolvem antes de agir: projeto, modelo publicado, classe do
# catálogo e o recorte visível ao ator. Projeto inexistente, modelo inexistente ou em rascunho
# levantam `ActiveRecord::RecordNotFound`. Projeto fora do alcance do ator só é sinalizado
# (`permitted_project?`): cada superfície responde o 403 no seu formato, antes de procurar o modelo.
class Organizations::RecordScope
  attr_reader :actor, :project

  def initialize(actor, project_identifier:, model_identifier:)
    @actor = actor
    @model_identifier = model_identifier
    @project = Organizations::Project.find_by!(identifier: project_identifier)
  end

  def permitted_project?
    actor.permitted_project?(project.identifier)
  end

  def schema_model
    @schema_model ||= project.models.live.includes(:project, :model_attributes).find_by!(identifier: @model_identifier)
  end

  def entry_class
    @entry_class ||= Organizations::Model::Entry.for(schema_model)
  end

  def visible_scope(action)
    entry_class.visible_to(actor, schema_model, action:)
  end

  def visible_record(action, id)
    entry_class.with_catalog_includes.merge(visible_scope(action)).find(id)
  end

  # Um registro na lixeira, com o mesmo recorte da ação: só a restauração o procura.
  def discarded_record(action, id)
    entry_class.discarded.visible_to(actor, schema_model, action:).find(id)
  end
end
