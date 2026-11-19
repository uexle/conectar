# The Activity of a home (the environment's and the project's): the events she reads (`audit:read`;
# records by her read scope), built once for the page, and the names its sentences need for the
# events of `@activity` only (as in the Activity).
module Organizations::HomeActivity
  extend ActiveSupport::Concern

  included do
    helper_method :activity_people, :activity_models
  end

  private
  def visible_activity
    @visible_activity ||= Organizations::AuditEvent.visible_to(current_tenant_user)
  end

  def activity_people
    @activity_people ||= helpers.record_history_people((@activity || []).select { |event| event.category == "record" })
  end

  def activity_models
    @activity_models ||= Organizations::Model.joins(:project).where(id: (@activity || []).filter_map(&:model_id).uniq)
      .pluck("organizations_models.id", "organizations_models.name", "organizations_projects.id", "organizations_projects.name")
      .to_h { |id, name, project_id, project| [ id, { name:, project_id:, project: } ] }
  end
end
