ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"
require_relative "test_helpers/api_test_helper"
require_relative "test_helpers/mail_test_helper"
require_relative "test_helpers/google_test_helper"
require_relative "test_helpers/query_budget_test_helper"
require_relative "test_helpers/entry_test_helper"
require_relative "test_helpers/model_attribute_test_helper"
require_relative "test_helpers/component_test_helper"
require_relative "test_helpers/settings_migration_test_helper"
require_relative "test_helpers/failed_tests_reporter"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Each test starts without installation-specific credentials and can supply its own values.
    setup do
      @test_configuration_keys = %w[GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET GOOGLE_SIMULATE CONNECTAR_STAFF_EMAIL CONNECTAR_STAFF_PASSWORD]
      @previous_test_configuration = ENV.slice(*@test_configuration_keys)
      @test_configuration_keys.each { |key| ENV.delete(key) }
      @previous_credentials = Rails.application.method(:credentials)
      credentials = ActiveSupport::OrderedOptions.new
      Rails.application.define_singleton_method(:credentials) { credentials }
    end

    teardown do
      Rails.application.define_singleton_method(:credentials, @previous_credentials)
      @test_configuration_keys.each { |key| ENV.delete(key) }
      ENV.update(@previous_test_configuration)
    end

    # Transactional tests roll back, so the next test creates a model with the same id and version
    # 0 and would read the previous test's class from the catalog cache.
    setup do
      Organizations::Model::Entry::CatalogCache.clear
    end

    # Non-transactional tests commit what they create. Fixture tables are reloaded by the next test,
    # so the control-plane tables without fixture (mail, audit, sessions, organizations, ...) are the
    # ones that leak, and a row pointing at a user the test created breaks the next fixture load (FK).
    # The list comes from the schema: a new table is covered without anyone adding it here.
    teardown do
      clean_control_plane_tables unless self.class.use_transactional_tests
    end

    def control_plane_tables_without_fixture
      with_fixture = @loaded_fixtures.values.map(&:table_name)
      ActiveRecord::Base.connection.tables - with_fixture - %w[schema_migrations ar_internal_metadata]
    end

    def clean_control_plane_tables
      connection = ActiveRecord::Base.connection
      connection.disable_referential_integrity do
        control_plane_tables_without_fixture.each { |table| connection.delete("DELETE FROM #{connection.quote_table_name(table)}") }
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
    # The side that observes repeats until it sees the other's effect, with a time cap (`repeat_until`),
    # never a fixed number of iterations; the assertion judges the coherence of what it read, not timing.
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

    # Calls the block until it returns a truthy value and returns that value. Past `timeout` seconds
    # (monotonic clock) without one, fails the test with `message`. Inside `concurrently` the failure
    # reaches the test through the threads' values. `pause` leaves the other thread room: a hot loop
    # starves it (a read loop starves the publication).
    def repeat_until(timeout: 30, pause: 0.002, message: "the expected effect was never seen")
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
      loop do
        value = yield
        return value if value

        flunk(message) if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
        sleep pause
      end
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

class ViewComponent::TestCase
  # A <template> keeps its markup out of the parsed page: read it from the source.
  def template(controller, target = "skeleton")
    Nokogiri::HTML5.fragment(rendered_content[%r{<template data-#{controller}-target="#{target}">(.*?)</template>}m, 1])
  end
end
