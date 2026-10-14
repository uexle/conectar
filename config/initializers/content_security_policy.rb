# Be sure to restart your server when you modify this file.

# Define an application-wide content security policy.
# See the Securing Rails Applications Guide for more information:
# https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  herb_dev = Rails.env.development? && ENV["HERB_DEV"] == "1"

  config.content_security_policy do |policy|
    policy.default_src :self
    policy.font_src    :self, :data, "https://fonts.bunny.net", "https://fonts.gstatic.com"
    policy.img_src     :self, :data
    policy.object_src  :none
    policy.script_src  :self
    if herb_dev
      policy.style_src :self, "https://fonts.bunny.net", "https://fonts.googleapis.com", :unsafe_inline
      policy.connect_src :self, "ws://localhost:8592", "ws://127.0.0.1:8592"
    else
      policy.style_src :self, "https://fonts.bunny.net", "https://fonts.googleapis.com"
      policy.connect_src :self
    end
    policy.base_uri :self
    policy.frame_ancestors :none
  end

  # Importmap inlines a <script type="importmap">; nonce replaces unsafe-inline.
  config.content_security_policy_nonce_generator = ->(request) {
    request.session.id.to_s.presence || SecureRandom.base64(16)
  }
  # Turbo copies this nonce onto the progress-bar <style>. HERB_DEV keeps
  # unsafe-inline and must not also get a style-src nonce (browsers ignore
  # unsafe-inline when a nonce is present).
  config.content_security_policy_nonce_directives = herb_dev ? %w[script-src] : %w[script-src style-src]
  # ReActionView injects javascript_include_tag at compile time (no request).
  config.content_security_policy_nonce_auto = !herb_dev
end
