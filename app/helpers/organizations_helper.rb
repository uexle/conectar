module OrganizationsHelper
  ORGANIZATION_STEPS = %w[ unrequested requested processing outcome ].freeze
  CANCEL_STEPS = %w[ unrequested requested canceling canceled ].freeze

  def organization_steps(organization)
    case organization.progress_status
    when "canceling", "canceled" then CANCEL_STEPS
    else ORGANIZATION_STEPS
    end
  end

  def organization_current_step(organization)
    case organization.progress_status
    when "unrequested" then 0
    when "requested" then 1
    when "processing", "canceling" then 2
    else 3
    end
  end

  def organization_step_class(organization, index)
    status = organization.progress_status
    return "step" if status == "unrequested" || index > organization_current_step(organization)

    color = case status
    when "error" then "error"
    when "canceling", "canceled" then "warning"
    else "success"
    end
    "step step-#{color}"
  end

  def organization_step_label(organization, key)
    if key == "outcome" && organization.errored?
      t("organizations.show.step_error")
    else
      t("organizations.show.step_#{key}")
    end
  end

  def organization_origin(slug)
    return if slug.blank?

    Tenancy::Host.origin(slug:, scheme: request.scheme, port: request.port)
  end

  def organization_retry_clock(organization)
    return unless organization.retry_waiting?

    total = [ (organization.retry_available_at - Time.current).ceil, 0 ].max
    hours, rest = total.divmod(3600)
    minutes, seconds = rest.divmod(60)
    format("%02d:%02d:%02d", hours, minutes, seconds)
  end

  def organization_retry_at_ms(organization)
    return unless organization.retry_waiting?

    (organization.retry_available_at.to_f * 1000).round
  end
end
