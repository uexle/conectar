ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"
require_relative "test_helpers/api_test_helper"
require_relative "test_helpers/mail_test_helper"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    def destroy_tenant(*slugs)
      slugs.each do |slug|
        Tenancy::Record.destroy_tenant(slug) if Tenancy::Record.tenant_exist?(slug)
      end
    end

    def provision_organization(platform_user, slug)
      organization = Platform::Organization.register(platform_user:, name: "Acme", slug:)
      Platform::ProvisionTenantJob.perform_now(organization)
      organization.reload
    end
  end
end

class ActionDispatch::IntegrationTest
  setup do
    host! "conectar.localhost"
  end
end
