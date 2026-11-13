# Connects and disconnects Google in Account → Security (ADR 0011). `create` starts the connection:
# a signed intent tied to this session and user, and a verifier that stays in this browser. `show`
# takes the signed return from the apex, spends it once and links the `sub` only for that same live,
# recently authenticated session. `destroy` removes the link. Starting and removing need a recent
# authentication and end the user's other sessions.
class Tenant::AccountIdentitiesController < TenantController
  include Authentication::HandoffProof
  include Authentication::RecentAuthentication

  VERIFIER_COOKIE = :google_connect_verifier

  prepend_before_action :protect_handoff_response, only: %i[ create show ]
  before_action :require_google, only: :create
  before_action -> { require_recent_authentication(reason: :connect_google) }, only: :create
  before_action -> { require_recent_authentication(reason: :disconnect_google) }, only: :destroy
  limit_rate :google_connect_start, only: :create, with: -> { google_rate_limited }
  limit_rate :google_connect_consume, only: :show, with: -> { google_rate_limited }

  def create
    verifier = SecureRandom.hex(32)
    intent = Authentication::Handoff.issue_intent(slug: Tenancy::Record.current_tenant, purpose: "connect",
      challenge: Authentication::Handoff.challenge_for(verifier), session_id: Current.session.id, user_id: current_tenant_user.id)
    remember_handoff_verifier(VERIFIER_COOKIE, verifier)
    redirect_to identity_entry_url(Authentication::ExternalProvider::PROVIDER, host: Tenancy::Host.apex, intent:, **Tenancy::Host.handoff_url_options(request)),
      allow_other_host: true, status: :see_other
  end

  def show
    claims, reason = consume_handoff_proof(VERIFIER_COOKIE, origin: "google_connect")
    reason ||= :unavailable unless Organizations::Identity.google_available?
    reason ||= :other_session unless claims && same_requester?(claims)
    reason ||= :not_recent unless Current.session.recently_authenticated?
    return reject_connection(reason) if reason

    identity = Organizations::Identity.connect(current_tenant_user, sub: claims["sub"])
    return reject_connection(:sub_unavailable, message: :identity_unavailable) unless identity

    audit_authentication("session.google_connected", auditable: audit_trail.current_actor, metadata: { provider: identity.provider })
    revoke_other_sessions
    IdentityMailer.connected(current_tenant_user).deliver_later if ApplicationMailer.configured?
    toast_notice!(:identity_connected)
    redirect_to account_section_path(:security)
  end

  def destroy
    identity = current_tenant_user.identities.find(params[:id])
    if identity.disconnect
      audit_authentication("session.google_disconnected", auditable: audit_trail.current_actor, metadata: { provider: identity.provider })
      revoke_other_sessions
      toast_notice!(:identity_disconnected)
    else
      toast_alert!(:identity_last_method)
    end
    redirect_to account_section_path(:security), status: :see_other
  end

  private
  # Same record as Tenant::AccountOtherSessions: one `session.revoked` with the ids that ended.
  def revoke_other_sessions
    ended = current_tenant_user.revoke_html_sessions(keep: Current.session)
    audit_authentication("session.revoked", auditable: audit_trail.current_actor, metadata: { count: ended.size, session_ids: ended.map(&:id) }) if ended.any?
  end

  def same_requester?(claims)
    claims["session_id"] == Current.session.id && claims["user_id"] == current_tenant_user.id
  end

  def require_google
    head :not_found unless Organizations::Identity.google_available?
  end

  def google_rate_limited
    forget_handoff_verifier(VERIFIER_COOKIE)
    toast_alert!(:rate_limited)
    redirect_to account_section_path(:security)
  end

  def reject_connection(reason, message: :identity_failed)
    audit_authentication("session.google_connect_rejected", outcome: "failure", metadata: { reason: })
    toast_alert!(message)
    redirect_to account_section_path(:security)
  end
end
