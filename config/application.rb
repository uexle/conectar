require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
# require "action_mailbox/engine"
# require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module ProjetoApi
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Request id, surface and tenant on every request log line (the actor is added by LogContext::Formatter).
    config.log_tags = [ :request_id, ->(request) { LogContext::RequestTags.for(request) } ]

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Blob URLs expire; the signed id is not authorization. See AttachmentDownloadAuthentication.
    config.active_storage.urls_expire_in = 10.minutes

    # Screen strings in English and Brazilian Portuguese; identifiers stay in English.
    config.i18n.available_locales = [ :en, :"pt-BR" ]
    config.i18n.default_locale = :en
    config.i18n.load_path += Dir[Rails.root.join("config/locales/**/*.yml")]

    # New interface (tokens, Geist, Ui:: components): on unless LEGACY_INTERFACE=1. docs/reference/style.md.
    def self.new_interface?(env) = env["LEGACY_INTERFACE"] != "1"
    config.x.new_interface = new_interface?(ENV)
  end
end
