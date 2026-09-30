require "test_helper"

class Tenancy::RecordTest < ActiveSupport::TestCase
  test "create_tenant opens that slug's sqlite file" do
    Tenancy::Record.create_tenant("acme") do
      assert_equal "acme", Tenancy::Record.current_tenant
      assert_match %r{test-tenants/acme/main\.sqlite3}, Tenancy::Record.connection_pool.db_config.database
    end
  ensure
    Tenancy::Record.destroy_tenant("acme") if Tenancy::Record.tenant_exist?("acme")
  end

  test "tenanted connections raise without a tenant" do
    Tenancy::Record.without_tenant do
      assert_raises ActiveRecord::Tenanted::NoTenantError do
        Tenancy::Record.connection_pool.lease_connection
      end
    end
  end

  test "TenantSelector locks an existing slug and 404s a missing one" do
    seen = nil
    selector = ActiveRecord::Tenanted::TenantSelector.new(->(_env) {
      seen = Tenancy::Record.current_tenant
      [ 200, { "content-type" => "text/plain" }, [ "ok" ] ]
    })

    missing = assert_raises ActiveRecord::Tenanted::TenantDoesNotExistError do
      selector.call(Rack::MockRequest.env_for("/", "HTTP_HOST" => "acme.conectar.localhost"))
    end
    assert_match(/acme/, missing.message)

    Tenancy::Record.create_tenant("acme")
    status, _headers, _body = selector.call(Rack::MockRequest.env_for("/", "HTTP_HOST" => "acme.conectar.localhost"))
    assert_equal 200, status
    assert_equal "acme", seen

    Tenancy::Record.without_tenant do
      seen = :unset
      selector.call(Rack::MockRequest.env_for("/", "HTTP_HOST" => "conectar.localhost"))
      assert_nil seen

      seen = :unset
      selector.call(Rack::MockRequest.env_for("/", "HTTP_HOST" => "admin.conectar.localhost"))
      assert_nil seen
    end
  ensure
    Tenancy::Record.destroy_tenant("acme") if Tenancy::Record.tenant_exist?("acme")
  end
end
