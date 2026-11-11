class Portal::HandoffsController < ApplicationController
  prepend_before_action :protect_response
  limit_rate :handoff_issue, only: :show, with: -> {
    toast_alert!(:rate_limited)
    redirect_to dashboard_path
  }

  def show
    organization = Platform::Organization.find_by(slug:) if slug
    unless organization&.success? && organization.created_by_platform_user_id == current_platform_user.id &&
        current_platform_user.email_verified? && challenge
      audit_handoff("handoff_denied", organization, outcome: "failure")
      return head :not_found
    end

    token = Tenancy::Handoff.issue(slug: organization.slug, email: current_platform_user.email, challenge:)
    audit_handoff("handoff_issued", organization)
    origin = Tenancy::Host.origin(slug: organization.slug, scheme: request.scheme, port: request.port)
    redirect_to "#{origin}#{consume_tenant_handoff_path(token:)}", allow_other_host: true
  end

  private

  def slug
    value = params[:slug]
    value if value.is_a?(String) && value.match?(/\A#{Tenancy::Host::LABEL}\z/)
  end

  def challenge
    value = params[:challenge]
    value if value.is_a?(String) && value.match?(Tenancy::Handoff::CHALLENGE_FORMAT)
  end

  def request_authentication
    session[:return_to_after_authenticating] = portal_handoff_path(slug:, challenge:)
    redirect_to unauthenticated_url
  end

  def protect_response
    response.set_header("Referrer-Policy", "no-referrer")
    response.set_header("Cache-Control", "no-store")
  end

  def audit_handoff(action, organization, **options)
    audit_authentication("session.#{action}", auditable: organization, extra: { organization_id: organization&.id }, **options)
  end
end
