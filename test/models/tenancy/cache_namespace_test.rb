require "test_helper"

class Tenancy::CacheNamespaceTest < ActiveSupport::TestCase
  test "prefixes with env and untenanted sentinel outside a tenant" do
    Tenancy::Record.without_tenant do
      assert_equal "#{Rails.env}:#{Tenancy::CacheNamespace::UNTENANTED}", Tenancy::CacheNamespace.call
    end
  end

  test "prefixes with env and current tenant slug" do
    Tenancy::Record.with_tenant("acme") do
      assert_equal "#{Rails.env}:acme", Tenancy::CacheNamespace.call
    end
  end

  test "rails cache isolates entries across tenants" do
    previous = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new(namespace: -> { Tenancy::CacheNamespace.call })

    Tenancy::Record.with_tenant("acme") { Rails.cache.write("greeting", "acme") }
    Tenancy::Record.with_tenant("beta") { Rails.cache.write("greeting", "beta") }

    assert_equal "acme", Tenancy::Record.with_tenant("acme") { Rails.cache.read("greeting") }
    assert_equal "beta", Tenancy::Record.with_tenant("beta") { Rails.cache.read("greeting") }
    assert_nil Tenancy::Record.without_tenant { Rails.cache.read("greeting") }
  ensure
    Rails.cache = previous
  end

  test "boot configures a lazy namespace callable without resolving Tenancy at assign time" do
    namespace = Rails.cache.options[:namespace]

    assert_respond_to namespace, :call
    assert_not_equal Tenancy::CacheNamespace, namespace
  end
end
