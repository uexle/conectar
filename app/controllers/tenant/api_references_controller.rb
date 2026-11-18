# The API reference of one table, in the tenant shell (/{project}/{model}/api/{section}): the public
# guide's sections built over the person's Api::Description, so it lists only the published models
# and operations she may use. Not cached: the file example carries a signed URL that expires.
class Tenant::ApiReferencesController < TenantController
  def show
    no_store
    @project = Organizations::Project.find_by!(identifier: params[:project_identifier])
    return render "forbidden", status: :forbidden unless current_tenant_user.permitted_project?(@project.identifier)

    @schema_model = @project.models.live.find_by!(identifier: params[:model_identifier])
    @description = Api::Description.new(@project, current_tenant_user, url_options: description_url_options)
    @model = @description.models.find { |model| model["identifier"] == @schema_model.identifier }
    return render_forbidden unless @model

    @guide = Api::Guide.new(origin: request.base_url, project: @project.identifier, model: @model, schemes:)
    section_id = params[:section] || Api::Guide::OPERATION_SECTIONS.fetch(@model["operations"].first["name"])
    raise ActiveRecord::RecordNotFound unless @guide.available?(section_id)

    @section = @guide.section(section_id)
  end

  private

  def description_url_options = { host: request.host, port: request.optional_port, protocol: request.scheme }

  # The schemes the environment accepts (Settings → Access), Bearer first.
  def schemes
    access = Organizations::Setting[:access]
    { "bearer" => access.jwt_enabled, "basic" => access.basic_enabled }.select { |_, enabled| enabled }.keys
  end
end
