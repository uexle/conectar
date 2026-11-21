require "test_helper"
require "open3"

class TestEnvironmentTest < ActiveSupport::TestCase
  test "boot ignores inherited provider settings and application credentials" do
    env = {
      "RAILS_ENV" => "test", "RAILS_MASTER_KEY" => "0" * 32,
      "GOOGLE_CLIENT_ID" => "external-id", "GOOGLE_CLIENT_SECRET" => "external-secret",
      "GOOGLE_SIMULATE" => "1", "CONNECTAR_STAFF_EMAIL" => "external@example.com",
      "CONNECTAR_STAFF_PASSWORD" => "external-password"
    }
    script = <<~RUBY
      require_relative "config/environment"
      keys = %w[GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET GOOGLE_SIMULATE CONNECTAR_STAFF_EMAIL CONNECTAR_STAFF_PASSWORD]
      abort "inherited settings" unless keys.none? { |key| ENV.key?(key) }
      abort "provider configured" if Authentication::ExternalProvider.configured?
      abort "credentials present" if Rails.application.credentials.google.present? || Rails.application.credentials.smtp.present?
    RUBY
    output, status = Open3.capture2e(env, RbConfig.ruby, "-e", script, chdir: Rails.root.to_s)
    assert status.success?, output
  end
end
