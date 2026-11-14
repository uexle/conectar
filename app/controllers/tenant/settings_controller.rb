class Tenant::SettingsController < TenantController
  # Each form of the page: the fields it may send and the tab a narrow screen comes back to.
  SECTIONS = {
    access: { fields: %i[ jwt_enabled basic_enabled ], tab: "settings-api" },
    authentication: { fields: %i[ password_enabled email_code_enabled google_enabled sign_up_enabled ], tab: "settings-authentication" }
  }.freeze

  # The attributes whose error a switch of the section already shows.
  CONTROLLED_ERRORS = { access: %i[ base ], authentication: %i[ google_enabled ] }.freeze

  require_permission "settings"

  before_action :set_sections

  def show
    prepare_page
  end

  def update
    name = SECTIONS.keys.find { params.key?(it) } || :access
    section = { access: @access, authentication: @authentication }.fetch(name)
    if section.update(params.expect(name => SECTIONS.dig(name, :fields)).except(*locked_keys))
      toast_settings_updated!
      redirect_to tenant_settings_path(section: SECTIONS.dig(name, :tab))
    else
      toast_alert_without_control!(section, CONTROLLED_ERRORS.fetch(name))
      prepare_page
      render :show, status: :unprocessable_content
    end
  end

  private
  def set_sections
    @access = Organizations::Setting[:access]
    @authentication = Organizations::Setting[:authentication]
    @google_available = Authentication::ExternalProvider.configured?
    @mail_available = ApplicationMailer.configured?
  end

  # Switches drawn disabled because the installation lacks what they need: saving keeps their value.
  def locked_keys
    [ (:google_enabled unless @google_available), (:email_code_enabled unless @mail_available),
      (:sign_up_enabled unless @mail_available || @google_available) ].compact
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
