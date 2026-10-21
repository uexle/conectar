ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"
require_relative "test_helpers/api_test_helper"
require_relative "test_helpers/mail_test_helper"
require_relative "test_helpers/google_test_helper"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Non-transactional tests commit what they create; a mail they deliver and the audit events of
    # what they change are recorded on the control plane and must not leak into the next test of the worker.
    # An identity left behind would also break the next fixture load (foreign key to platform_users).
    teardown do
      unless self.class.use_transactional_tests
        Platform::MailDelivery.delete_all
        Platform::AuditEvent.delete_all
        Platform::Identity.delete_all
      end
    end

    # `Tenancy::Record.destroy_tenant` apaga os arquivos mas pode deixar o pool do slug (com a
    # conexão aberta no arquivo apagado) no handler. O teste seguinte do mesmo worker que provisiona
    # o slug herda esse pool e o seed enxerga os dados do teste anterior ("Email has already been
    # taken"), ou o banco novo nunca é o que a conexão usa ("database does not exist"). O pool sai
    # sempre, com o slug como string: é a chave que o gem usa para o shard.
    def destroy_tenant(*slugs)
      slugs.each do |slug|
        Tenancy::Record.destroy_tenant(slug) if Tenancy::Record.tenant_exist?(slug)
        discard_tenant_pool(slug)
      end
    end

    def discard_tenant_pool(slug)
      handler = Tenancy::Record.connection_handler
      handler.connection_pool_names.each do |name|
        [ ActiveRecord.writing_role, ActiveRecord.reading_role ].each do |role|
          handler.remove_connection_pool(name, role:, shard: slug.to_s)
        end
      end
    end

    # Transactional tests share one connection between threads: each statement is atomic and the
    # threads interleave between them, which is what the single-use guards must survive.
    def concurrently(count)
      start = Queue.new
      threads = Array.new(count) do
        Thread.new do
          start.pop
          yield
        end
      end
      count.times { start << true }
      threads.map(&:value)
    end

    # A tenanted model only connects inside a tenant: never ask it for its schema untenanted.
    def tenant_column_names(model, slug: "schemacols")
      Tenancy::Record.create_tenant(slug)
      Tenancy::Record.with_tenant(slug) { model.column_names }
    ensure
      destroy_tenant slug
    end

    # O job engole o erro (`error` + `Rails.error.report`): sem isto o teste só falha adiante, com
    # "tenant does not exist", longe da causa.
    def provision_organization(platform_user, slug)
      discard_tenant_pool(slug)
      organization = Platform::Organization.register(platform_user:, name: "Acme", slug:)
      reported = ProvisionErrors.new
      Rails.error.subscribe(reported)
      begin
        Platform::ProvisionTenantJob.perform_now(organization)
      ensure
        Rails.error.unsubscribe(reported)
      end
      organization.reload
      raise "provisioning #{slug.inspect} ended #{organization.status}: #{reported.messages.join(' | ')}" unless organization.status == "success"

      organization
    end

    class ProvisionErrors
      attr_reader :messages

      def initialize = @messages = []

      def report(error, **)
        @messages << "#{error.class}: #{error.message}\n#{Array(error.backtrace).first(8).join("\n")}"
      end
    end
  end
end

class ActionDispatch::IntegrationTest
  setup do
    host! "conectar.localhost"
  end
end
