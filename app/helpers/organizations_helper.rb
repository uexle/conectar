module OrganizationsHelper
  SETUP_STEPS = %i[ plan environment creation ready ].freeze

  # The screen of the wizard in Início. Without an organization (or with a new attempt allowed)
  # `step: "environment"` moves past the plan; then the organization's status, and once it is
  # ready, `:ready` on the first look after watching the creation, `:return` (the welcome again) on
  # the next few visits and `:shortcut` after that.
  def setup_screen(organization, step: nil, ready: false, welcoming: true)
    environment = step == "environment"
    if organization.new_record? || (organization.retry_allowed? && environment)
      return :plan unless environment

      sign_in_method_missing? ? :password : :environment
    elsif organization.success?
      if ready then :ready
      elsif welcoming then :return
      else :shortcut
      end
    else
      organization.status.to_sym
    end
  end

  # Where the screen sits in SETUP_STEPS: past the last when all are done, nil without the stepper.
  def setup_step(screen)
    case screen
    when :plan then 1
    when :environment, :password then 2
    when :ready then SETUP_STEPS.size + 1
    when :return, :shortcut then nil
    else 3
    end
  end

  def setup_steps = SETUP_STEPS.map { |key| t("portal.dashboards.show.steps.#{key}") }

  def organization_handoff_url(organization)
    "#{organization_origin(organization.slug)}#{new_tenant_handoff_path}" if organization.success?
  end

  def organization_origin(slug)
    return if slug.blank?

    Tenancy::Host.origin(slug:, scheme: request.scheme, port: request.port)
  end
end
