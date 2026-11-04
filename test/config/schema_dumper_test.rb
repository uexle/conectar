require "test_helper"

# Every new tenant is born from db/tenants_schema.rb, so a published-model table (`p<project>_<model>`)
# dumped from a development tenant would become a table of every organization.
class SchemaDumperTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown { destroy_tenant "dumporg" }

  test "the tenant schema file has no published-model table" do
    schema = Rails.root.join("db/tenants_schema.rb").read

    assert_empty schema.scan(/^\s*(?:create_table|add_foreign_key) "(p\d+_\w+)"/).flatten.uniq
    assert_match(/create_table "organizations_models"/, schema)
  end

  test "the tenant dump leaves published-model tables out" do
    Tenancy::Record.create_tenant("dumporg")

    dump = Tenancy::Record.with_tenant("dumporg") do
      Tenancy::Record.connection.create_table("p7_dumped") { |t| t.string :name }
      dump_schema(Tenancy::Record.connection_pool)
    end

    assert_not dump.include?("p7_dumped"), "p7_dumped leaked into the tenant dump"
    assert_includes dump, %(create_table "organizations_models")
    assert_includes dump, %(create_table "organizations_settings")
  end

  test "the ignore pattern only matches published-model tables" do
    assert_includes dump_schema(ActiveRecord::Base.connection_pool), %(create_table "platform_users")
    %w[platform_users organizations_models organizations_settings platform_settings project_settings].each do |table|
      assert_not ignored?(table), "#{table} must stay in the schema"
    end
    assert ignored?("p48_anexos")
  end

  private
    def dump_schema(pool)
      StringIO.new.tap { |stream| ActiveRecord::SchemaDumper.dump(pool, stream) }.string
    end

    def ignored?(table)
      ActiveRecord::SchemaDumper.ignore_tables.any? { |pattern| pattern === table }
    end
end
