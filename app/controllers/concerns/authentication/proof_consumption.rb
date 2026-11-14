# The tenant's consumption of a signed proof (ADR 0008, 0011): the portal's handoff and each Google
# return (Authentication::ProviderPurpose). One skeleton for all: the responses of the flow are never
# cached nor passed on as a referrer, the consumption is rate limited (the verifier goes, the toast
# says so and the browser goes where a refusal goes), the proof is spent once, and every refusal is
# recorded with its reason alone, never the email. The controller names what it consumes, what it
# does with the claims, its own reasons, and where and how a refusal is said: by default the generic
# credential error in the login card; elsewhere a toast (docs/reference/style.md § Mensagens).
module Authentication::ProofConsumption
  extend ActiveSupport::Concern

  include Authentication::HandoffProof

  included do
    class_attribute :consumed_proof, :provider_purpose, instance_accessor: false
  end

  class_methods do
    # `action` spends the proofs of `origin`, bound to this browser by `cookie`, under the `limit` of
    # RateLimits::LIMITS; a refusal is recorded as `rejection_event`. `protect` names the other actions
    # of the flow whose responses carry a proof or an intent (where it starts).
    def consumes_proof(action, origin:, cookie:, limit:, rejection_event:, protect: [])
      self.consumed_proof = { origin:, cookie:, rejection_event: }.freeze
      prepend_before_action :protect_handoff_response, only: [ *protect, action ]
      limit_rate limit, only: action, with: -> { proof_rate_limited }
    end

    # A Google return by the name of its purpose: `create` starts it (Authentication::ProviderHandoff)
    # and `show` consumes it, each under the purpose's own limit.
    def consumes_provider_proof(name)
      self.provider_purpose = Authentication::ProviderPurpose.fetch(name.to_s)
      consumes_proof :show, origin: provider_purpose.origin, cookie: provider_purpose.verifier_cookie,
        limit: provider_purpose.consume_limit, rejection_event: provider_purpose.rejection_event, protect: %i[ create ]
      limit_rate provider_purpose.start_limit, only: :create, with: -> { proof_rate_limited }
    end
  end

  private
  # `[claims, nil]` or `[nil, reason]` (Authentication::HandoffProof#consume_handoff_proof).
  def consume_proof
    consume_handoff_proof(self.class.consumed_proof[:cookie], origin: self.class.consumed_proof[:origin])
  end

  # `message` reaches the channel of the controller, when it has more than one thing to say.
  def refuse_proof(reason, **message)
    audit_authentication(self.class.consumed_proof[:rejection_event], outcome: "failure", actor: proof_refusal_actor, metadata: { reason: })
    show_proof_refusal(**message)
    redirect_to proof_refusal_path
  end

  def proof_rate_limited
    forget_handoff_verifier(self.class.consumed_proof[:cookie])
    toast_alert!(:rate_limited)
    redirect_to proof_refusal_path
  end

  # Signed out, nobody acts; Account → Security records the signed-in user.
  def proof_refusal_actor = nil
  def proof_refusal_path = tenant_login_path
  def show_proof_refusal = flash[:auth_error] = "invalid_credentials"
end
