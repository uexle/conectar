# Be sure to restart your server when you modify this file.

# Define an application-wide content security policy.
# See the Securing Rails Applications Guide for more information:
# https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.font_src    :self, :data, "https://fonts.bunny.net", "https://fonts.gstatic.com"
    policy.img_src     :self, :data
    policy.object_src  :none
    policy.script_src  :self
    policy.style_src   :self, "https://fonts.bunny.net", "https://fonts.googleapis.com"
    policy.connect_src :self
    policy.base_uri    :self
    policy.frame_ancestors :none
  end

  # Importmap inlines a <script type="importmap">; nonce replaces unsafe-inline.
  config.content_security_policy_nonce_generator = ->(request) {
    request.session.id.to_s.presence || SecureRandom.base64(16)
  }
  config.content_security_policy_nonce_directives = %w(script-src)
  config.content_security_policy_nonce_auto = true
end
