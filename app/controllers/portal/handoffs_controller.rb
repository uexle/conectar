class Portal::HandoffsController < ApplicationController
  prepend_before_action :protect_response
  limit_rate :handoff_start, only: :create, with: -> { handoff_rate_limited }
  limit_rate :handoff_issue, only: :show, with: -> { handoff_rate_limited }
  before_action :authorize_handoff

  def create
    start_token = Platform::HandoffIntent.start(session: Current.session, slug: @organization.slug)
    redirect_to new_tenant_handoff_url(host: @host, start_token:, **Tenancy::Host.handoff_url_options(request)),
      allow_other_host: true, status: :see_other
  end

  def show
    challenge = params[:challenge]
    unless Platform::HandoffIntent.claim(params[:intent_token], session: Current.session, slug: @organization.slug, challenge:)
      return deny_handoff
    end

    token = Tenancy::Handoff.issue(slug: @organization.slug, email: current_platform_user.email, challenge:)
    audit_handoff("handoff_issued")
    redirect_to consume_tenant_handoff_url(host: @host, token:, **Tenancy::Host.handoff_url_options(request)),
      allow_other_host: true
  end

  private

  def authorize_handoff
    slug = params[:slug]
    @host = Tenancy::Host.tenant_hostname(slug)
    @organization = Platform::Organization.find_by(slug:) if @host
    return if @organization&.success? && @organization.created_by_platform_user_id == current_platform_user.id &&
      current_platform_user.email_verified?

    deny_handoff
  end

  def deny_handoff
    audit_handoff("handoff_denied", outcome: "failure")
    head :not_found
  end

  def handoff_rate_limited
    toast_alert!(:rate_limited)
    redirect_to dashboard_path, status: :see_other
  end

  def request_authentication
    session[:return_to_after_authenticating] = dashboard_path
    redirect_to unauthenticated_url, status: :see_other
  end

  def protect_response
    response.set_header("Referrer-Policy", "no-referrer")
    response.set_header("Cache-Control", "no-store")
  end

  def audit_handoff(action, **options)
    audit_authentication("session.#{action}", auditable: @organization, extra: { organization_id: @organization&.id }, **options)
  end
end
