# The "Records" group of the command palette: records of the project's published models that the
# person may read (same visible scope as the listings), found with the relation pickers' LIKE.
class TenantPaletteRecordsController < TenantController
  MIN_QUERY = 2
  PER_MODEL = 5
  TOTAL = 12

  def index
    project = Organizations::Project.find_by!(identifier: params[:project])
    return head :forbidden unless current_tenant_user.permitted_project?(project.identifier)

    @project = project
    @matches = params[:q].to_s.strip.length < MIN_QUERY ? [] : matches(project, params[:q].to_s.strip)
    render layout: false
  end

  private

  def matches(project, query)
    found = []
    published_models_for(project).each do |model|
      klass = Organizations::Model::Entry.for(model)
      scope = klass.filter_choice_query(klass.visible_to(current_tenant_user, model, action: :read), query)
      scope.order(:id).limit([ PER_MODEL, TOTAL - found.size ].min).each { |record| found << { model:, record:, label: label_for(klass, record) } }
      break if found.size >= TOTAL
    end
    found
  end

  # `#id · first searchable value`: a model has no display field yet.
  def label_for(klass, record)
    text = Array(klass.listing_catalog&.search).filter_map { |column| record.read_attribute(column).presence }.first
    [ "##{record.id}", text&.to_s&.truncate(60) ].compact.join(" · ")
  end
end
