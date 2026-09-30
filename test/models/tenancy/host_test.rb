require "test_helper"

class Tenancy::HostTest < ActiveSupport::TestCase
  test "classifies the apex as untenanted" do
    assert_equal :apex, Tenancy::Host.kind("conectar.localhost")
    assert_nil Tenancy::Host.slug("conectar.localhost")
    assert_nil Tenancy::Host.tenant_slug("conectar.localhost")
  end

  test "classifies admin as staff, not a tenant" do
    assert_equal :admin, Tenancy::Host.kind("admin.conectar.localhost")
    assert_nil Tenancy::Host.tenant_slug("admin.conectar.localhost")
  end

  test "classifies reserved slugs without activating a tenant" do
    assert_equal :reserved, Tenancy::Host.kind("dashboard.conectar.localhost")
    assert_equal "dashboard", Tenancy::Host.slug("dashboard.conectar.localhost")
    assert_nil Tenancy::Host.tenant_slug("dashboard.conectar.localhost")
  end

  test "classifies a valid organization slug as a tenant" do
    assert_equal :tenant, Tenancy::Host.kind("acme.conectar.localhost")
    assert_equal "acme", Tenancy::Host.tenant_slug("acme.conectar.localhost")
  end

  test "rejects labels that are not a slug" do
    assert_equal :unknown, Tenancy::Host.kind("ab.conectar.localhost")
    assert_equal :unknown, Tenancy::Host.kind("not_a_slug.conectar.localhost")
    assert_equal :unknown, Tenancy::Host.kind("foo.bar.conectar.localhost")
    assert_nil Tenancy::Host.tenant_slug("ab.conectar.localhost")
  end

  test "does not treat www as a tenant" do
    assert_equal :apex, Tenancy::Host.kind("www.conectar.localhost")
    assert Tenancy::Host.www?("www.conectar.localhost")
    assert_not Tenancy::Host.www?("conectar.localhost")
    assert_nil Tenancy::Host.tenant_slug("www.conectar.localhost")
  end

  test "builds a tenant origin for the current environment" do
    assert_equal "https://acme.conectar.localhost", Tenancy::Host.origin(slug: "acme")
    assert_equal "http://acme.conectar.localhost:3000", Tenancy::Host.origin(slug: "acme", scheme: "http", port: 3000)
  end

  test "host authorization entries allow apex and slug-shaped labels without the database" do
    entries = Tenancy::Host.host_authorization_entries(apex: "example.com")
    permissions = ActionDispatch::HostAuthorization::Permissions.new(entries)

    assert permissions.allows?("example.com")
    assert permissions.allows?("admin.example.com")
    assert permissions.allows?("www.example.com")
    assert permissions.allows?("acme.example.com")
    assert permissions.allows?("dashboard.example.com")

    assert_not permissions.allows?("ab.example.com")
    assert_not permissions.allows?("not_a_slug.example.com")
    assert_not permissions.allows?("foo.bar.example.com")
    assert_not permissions.allows?("evil.com")
    assert_not permissions.allows?("admin.evil.com")
  end
end
