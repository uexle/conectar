require "test_helper"

class SolidCacheConfigTest < ActiveSupport::TestCase
  test "cache.yml does not use Solid Cache shard shorthand" do
    path = Rails.root.join("config/cache.yml")
    production = YAML.safe_load(ERB.new(path.read).result, aliases: true).fetch("production")

    assert_nil production["database"]
    assert_nil production["databases"]
    assert_nil production["connects_to"]
  end

  test "production wires solid cache with a Symbol database name" do
    source = Rails.root.join("config/environments/production.rb").read

    assert_match(
      /config\.solid_cache\.connects_to\s*=\s*\{\s*database:\s*\{\s*writing:\s*:cache\s*\}\s*\}/,
      source
    )
  end
end
