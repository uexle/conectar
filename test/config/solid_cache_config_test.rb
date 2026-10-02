require "test_helper"

class SolidCacheConfigTest < ActiveSupport::TestCase
  test "production cache uses connects_to database so tenant requests can rate-limit" do
    path = Rails.root.join("config/cache.yml")
    production = YAML.safe_load(ERB.new(path.read).result, aliases: true).fetch("production")

    assert production["connects_to"].present?, "use connects_to.database, not database:"
    assert_nil production["database"]
    assert_nil production["databases"]
    assert_equal "cache", production.dig("connects_to", "database", "writing")
  end
end
