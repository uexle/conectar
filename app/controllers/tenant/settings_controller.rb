class Tenant::SettingsController < TenantController
  require_permission "settings"

  before_action :set_sections

  def show
    prepare_page
  end

  def update
    name = params.key?(:authentication) ? :authentication : :access
    section = instance_variable_get("@#{name}")
    if section.update(section_params(name))
      toast_settings_updated!
      # A narrow screen comes back to the tab of the form it sent.
      redirect_to tenant_settings_path(section: name == :access ? "settings-api" : "settings-authentication")
    else
      toast_alert!(section.errors.full_messages, now: true)
      prepare_page
      render :show, status: :unprocessable_content
    end
  end

  private
  def set_sections
    @access = Organizations::Setting[:access]
    @authentication = Organizations::Setting[:authentication]
    @google_available = Platform::Identity.google_configured?
  end

  def section_params(name)
    name == :access ? params.expect(access: [ :jwt_enabled, :basic_enabled ]) : params.expect(authentication: [ :google_enabled ])
  end

  def prepare_page
    @organization = Platform::Organization.find_by!(slug: Tenancy::Record.current_tenant)
    @plan_limited = Platform::Organization.limited_for?(@organization.slug)
    @plan_usage = [
      { key: :projects, count: Organizations::Project.count, limit: Organizations::Project::PLAN_LIMIT },
      { key: :tables, count: Organizations::Model.counted_toward_plan_limit.count, limit: Organizations::Model::PLAN_LIMIT },
      { key: :people, count: Organizations::User.count, limit: Organizations::User::PLAN_LIMIT }
    ]
    @sample_collection = sample_collection
  end

  # The first published model the person can read, for the second line of the quick test.
  def sample_collection
    accessible_projects.each do |project|
      model = published_models_for(project).first
      return "/api/projects/#{project.identifier}/#{model.identifier}" if model
    end
    nil
  end
end
