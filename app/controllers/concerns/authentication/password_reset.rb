module Authentication::PasswordReset
  extend ActiveSupport::Concern

  included do
    layout "auth"
    allow_unauthenticated_access
    redirect_authenticated_users
    limit_rate :password_reset, only: :create, with: -> {
      toast_alert!(:rate_limited)
      redirect_to password_request_path
    }
    before_action :set_reset_user_by_token, only: %i[ edit update ]
    helper_method :password_request_path, :password_update_path, :password_login_path, :password_reset_sent_to
  end

  def new
    render "passwords/new"
  end

  def create
    email = params.expect(:email)
    user = user_class.find_by(email:)
    PasswordsMailer.reset(user, edit_password_url_for(user)).deliver_later if user
    audit_reset_request(email, user)

    # The card says it was sent and keeps the address for "send again": in the flash (the signed
    # session cookie), never in the URL. The same for an address without an account.
    flash[:password_reset_sent_to] = email
    redirect_to password_request_path
  end

  def edit
    render "passwords/edit"
  end

  def update
    revoked = @reset_user.sessions.pluck(:id)
    if @reset_user.update(password_params)
      @reset_user.verify_email!
      @reset_user.sessions.destroy_all
      audit_authentication("password.reset_completed", auditable: @reset_user, actor: @reset_user)
      audit_authentication("session.revoked", auditable: @reset_user, actor: @reset_user, metadata: { reason: :password_reset, count: revoked.size, session_ids: revoked }) if revoked.any?
      toast_password_reset!
      redirect_to password_login_path
    else
      render "passwords/edit", status: :unprocessable_entity
    end
  end

  private
  # Same work whether or not the account exists: one insert either way, so the answer and the time
  # do not tell them apart. Without an account only the fingerprint of the typed email is kept.
  def audit_reset_request(email, user)
    audit_authentication("password.reset_requested", actor: nil, auditable: user,
      metadata: (user ? {} : { email_hmac: Audit::Fingerprint.of(email) }))
  end

  def set_reset_user_by_token
    @reset_user = user_class.find_by_password_reset_token!(params[:token])
  rescue ActiveSupport::MessageVerifier::InvalidSignature
    toast_alert!(:password_reset_invalid)
    redirect_to password_request_path
  end

  def password_reset_sent_to
    flash[:password_reset_sent_to].to_s.presence
  end

  def password_params
    { password: params.expect(:password), password_confirmation: params.expect(:password_confirmation) }
  end

  def user_class
    raise NotImplementedError, "#{self.class} must define #user_class"
  end

  def password_request_path
    new_password_path
  end

  def password_update_path
    update_password_path(params[:token])
  end

  def password_login_path
    login_path
  end

  def edit_password_url_for(user)
    edit_password_url(user.password_reset_token, **surface_url_options)
  end

  def surface_url_options
    options = { host: request.host, protocol: request.ssl? ? "https" : "http" }
    options[:port] = request.port unless [ 80, 443 ].include?(request.port)
    options
  end
end
