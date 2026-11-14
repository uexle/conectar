# The tenant's open sign up with Google (Settings → Authentication, ADR 0011). `create` starts it
# like the sign-in: a signed `sign_up` intent for the apex and a verifier that stays in this browser.
# `show` spends the signed return once and, with the way still open and room in the plan, creates the
# verified account in `members`, links the `sub` and opens the session. It never links an existing
# account (that is the sign-in's) and never says why it refused: one generic message at /signup.
class Tenant::GoogleSignUpsController < TenantController
  include Authentication::ProofConsumption
  include Authentication::ProviderHandoff

  allow_unauthenticated_access
  redirect_authenticated_users only: :create
  consumes_provider_proof :sign_up
  prepend_before_action -> { head :not_found unless Organizations::Setting[:authentication].google_sign_up? }

  def create
    return redirect_to tenant_signup_path if Organizations::User.plan_limit_reached?

    start_provider_handoff(self.class.provider_purpose.verifier_cookie, purpose: self.class.provider_purpose.name)
  end

  def show
    claims, reason = consume_proof
    reason ||= :plan_limit if Organizations::User.plan_limit_reached?
    reason ||= :unverified unless claims && claims["email_verified"] == true
    return refuse_proof(reason) if reason
    return refuse_proof(:unavailable_account) unless sign_up_with(claims)

    redirect_to tenant_root_path
  end

  private
  # The account, its link and the session stand together or not at all.
  def sign_up_with(claims)
    Organizations::User.transaction do
      user = Organizations::User.sign_up_with_google(**claims.slice("sub", "email", "first_name", "last_name").symbolize_keys)
      raise ActiveRecord::Rollback unless user

      start_new_session_for(user, method: :google, recent: false)
      audit_authentication("account.signed_up", auditable: user, actor: user, metadata: { method: :google })
      true
    end
  end

  # The browser gets one message at /signup, whatever the reason.
  def proof_refusal_path = tenant_signup_path
  def show_proof_refusal = toast_alert!(:google_sign_up_failed)
end
