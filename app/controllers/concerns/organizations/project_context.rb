module Organizations::ProjectContext
  extend ActiveSupport::Concern

  included do
    helper_method :current_project, :accessible_projects
  end

  private
  def accessible_projects
    return Organizations::Project.none unless current_tenant_user

    @accessible_projects ||= current_tenant_user.accessible_projects
  end

  def current_project
    return unless current_tenant_user

    @current_project ||= begin
      identifier = params[:project_identifier].presence || cookies.signed[:project_identifier]
      project = Organizations::Project.current_for(current_tenant_user, identifier:)
      remember_current_project(project) if project && params[:project_identifier] == project.identifier
      project
    end
  end

  def remember_current_project(project)
    cookies.signed.permanent[:project_identifier] = {
      value: project.identifier,
      httponly: true,
      same_site: :lax,
      secure: Rails.env.production?
    }
  end
end
