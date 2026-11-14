# Connects and disconnects Google in Account → Security (ADR 0011). `create` starts the connection:
# a signed intent tied to this session and user, and a verifier that stays in this browser. `show`
# takes the signed return from the apex, spends it once and links the `sub` only for that same live,
# recently authenticated session. Disconnecting is the portal's (Authentication::IdentityDisconnection).
# Connecting needs a recent authentication and ends the user's other sessions.
class Tenant::AccountIdentitiesController < TenantController
  include Authentication::IdentityConnection
  include Authentication::IdentityDisconnection
  include Authentication::ProofConsumption
  include Authentication::ProviderHandoff

  before_action :require_provider, only: :create
  before_action -> { require_recent_authentication(reason: :connect_google) }, only: :create
  consumes_provider_proof :connect

  def create
    start_provider_handoff(session_id: Current.session.id, user_id: current_tenant_user.id)
  end

  def show
    claims, reason = consume_proof
    reason ||= :unavailable unless Organizations::Identity.google_available?
    reason ||= :other_session unless claims && same_requester?(claims)
    reason ||= :not_recent unless Current.session.recently_authenticated?
    return refuse_proof(reason) if reason

    identity = Organizations::Identity.connect(current_tenant_user, provider: Organizations::Identity::PROVIDER, uid: claims["sub"])
    return refuse_proof(:sub_unavailable, message: :identity_unavailable) unless identity

    complete_identity_connection(current_tenant_user, identity, to: account_section_path(:security))
  end

  private
  def same_requester?(claims)
    claims["session_id"] == Current.session.id && claims["user_id"] == current_tenant_user.id
  end

  # Signed in here: the refusal records the user, and the toast says it in Account → Security.
  def proof_refusal_actor = :current
  def proof_refusal_path = account_section_path(:security)
  def show_proof_refusal(message: :identity_failed) = toast_alert!(message)
end
