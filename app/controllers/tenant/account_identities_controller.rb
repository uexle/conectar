# Connects and disconnects Google in Account → Security (ADR 0011). `create` starts the connection:
# a signed intent tied to this session and user, and a verifier that stays in this browser. `show`
# takes the signed return from the apex, spends it once and links the `sub` only for that same live,
# recently authenticated session. Disconnecting is the portal's (Authentication::IdentityDisconnection).
# Connecting needs a recent authentication and ends the user's other sessions.
class Tenant::AccountIdentitiesController < TenantController
  include Authentication::ProviderHandoff
  include Authentication::IdentityDisconnection

  VERIFIER_COOKIE = :google_connect_verifier

  prepend_before_action :protect_handoff_response, only: %i[ create show ]
  before_action :require_provider, only: :create
  before_action -> { require_recent_authentication(reason: :connect_google) }, only: :create
  limit_rate :google_connect_start, only: :create, with: -> { provider_rate_limited(VERIFIER_COOKIE, to: account_section_path(:security)) }
  limit_rate :google_connect_consume, only: :show, with: -> { provider_rate_limited(VERIFIER_COOKIE, to: account_section_path(:security)) }

  def create
    start_provider_handoff(VERIFIER_COOKIE, purpose: "connect", session_id: Current.session.id, user_id: current_tenant_user.id)
  end

  def show
    claims, reason = consume_handoff_proof(VERIFIER_COOKIE, origin: "google_connect")
    reason ||= :unavailable unless Organizations::Identity.google_available?
    reason ||= :other_session unless claims && same_requester?(claims)
    reason ||= :not_recent unless Current.session.recently_authenticated?
    return reject_connection(reason) if reason

    identity = Organizations::Identity.connect(current_tenant_user, provider: Organizations::Identity::PROVIDER, uid: claims["sub"])
    return reject_connection(:sub_unavailable, message: :identity_unavailable) unless identity

    audit_authentication("session.google_connected", auditable: audit_trail.current_actor, metadata: { provider: identity.provider })
    audit_revoked_sessions(current_tenant_user.revoke_html_sessions(keep: Current.session))
    IdentityMailer.connected(current_tenant_user).deliver_later if ApplicationMailer.configured?
    toast_notice!(:identity_connected)
    redirect_to account_section_path(:security)
  end

  private
  def same_requester?(claims)
    claims["session_id"] == Current.session.id && claims["user_id"] == current_tenant_user.id
  end

  def reject_connection(reason, message: :identity_failed)
    audit_authentication("session.google_connect_rejected", outcome: "failure", metadata: { reason: })
    toast_alert!(message)
    redirect_to account_section_path(:security)
  end
end
