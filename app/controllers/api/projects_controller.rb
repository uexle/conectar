class Api::ProjectsController < Api::BaseController
  before_action :enforce_projects_permission

  def index
    page = paginated(project_scope)
    return if performed?

    projects, meta = page
    render_data(projects.map { |project| serialized_project(project) }, meta: meta)
  end

  def show
    render_data(serialized_project(visible_project, models: true))
  end

  def create
    project = Organizations::Project.create_for(Current.api_user, name: create_params[:name])
    if project.persisted?
      render_data(serialized_project(project, models: true), status: :created)
    else
      render_model_failure(project)
    end
  end

  def update
    project = visible_project
    if project.update(update_params)
      render_data(serialized_project(project, models: true))
    else
      render_model_failure(project)
    end
  end

  def destroy
    project = visible_project
    if project.remove
      head :no_content
    else
      render_model_failure(project)
    end
  end

  private
  def enforce_projects_permission
    return if Current.api_user.allow?(:projects, Permission::ACTIONS.fetch(action_name), project: "*")

    render_forbidden
  end

  def project_scope
    Organizations::Project.visible_to(Current.api_user, resource: "projects", action: Permission::ACTIONS.fetch(action_name))
  end

  def visible_project
    project_scope.find_by!(identifier: params[:identifier])
  end

  def create_params
    require_data.permit(:name).to_h.symbolize_keys
  end

  def update_params
    require_data.permit(:name)
  end

  def serialized_project(project, models: false)
    data = {
      "identifier" => project.identifier,
      "name" => project.name
    }
    data["models"] = serialized_models(project) if models
    data
  end

  def serialized_models(project)
    published_models_for(project).map { |model| serialized_model(model) }
  end

  def published_models_for(project)
    project.models
      .live
      .includes(model_attributes: [ :related_model, :junction_model ], unique_keys: { members: :model_attribute })
      .order(:identifier)
  end

  def serialized_model(model)
    {
      "identifier" => model.identifier,
      "name" => model.name,
      "owned" => model.owned?,
      "junction" => model.junction?,
      "attributes" => model.model_attributes.filter_map { |attribute| serialized_attribute(attribute) },
      "unique_keys" => model.unique_keys.select(&:applied?).map { |key| serialized_unique_key(key) }
    }
  end

  # Só chaves aplicadas: a remoção pedida segue valendo até a publicação largar o índice.
  def serialized_unique_key(key)
    { "attributes" => key.members.map { |member| member.model_attribute.identifier } }
  end

  def serialized_attribute(attribute)
    return if attribute.applied_at.blank?

    {
      "identifier" => attribute.identifier,
      "kind" => attribute.kind,
      "required" => attribute.applied_required?,
      "unique" => attribute.applied_unique?,
      "enum_values" => attribute.enum_value_names.presence,
      "cardinality" => attribute.applied_cardinality,
      "related_identifier" => attribute.related_model&.identifier,
      "junction_identifier" => attribute.junction_model&.identifier
    }
  end
end
