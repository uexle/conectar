require "test_helper"

class TestHelperTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  test "cleans every primary table without fixture and keeps fixture users" do
    user = Platform::User.create!(first_name: "Leak", last_name: "User", email: "leak@example.com", password: "password123", password_confirmation: "password123")
    Platform::Session.create!(platform_user: user)
    Platform::EmailCode.create!(user:, email: user.email, purpose: "sign_in", code_digest: "x", expires_at: 1.hour.from_now)
    Platform::Organization.register(platform_user: user, name: "Leak", slug: "leakcp")
    seeded = %w[platform_sessions platform_email_codes platform_organizations]
    connection = ActiveRecord::Base.connection
    seeded.each { |table| assert_operator connection.select_value("SELECT COUNT(*) FROM #{table}"), :>, 0, "#{table} not seeded" }

    clean_control_plane_tables

    seeded.each { |table| assert_equal 0, connection.select_value("SELECT COUNT(*) FROM #{table}"), "#{table} not cleaned" }
    control_plane_tables_without_fixture.each do |table|
      assert_equal 0, connection.select_value("SELECT COUNT(*) FROM #{connection.quote_table_name(table)}"), "#{table} not cleaned"
    end
    assert_operator Platform::User.where.not(id: user.id).count, :>, 0
  ensure
    leaked = Platform::User.where(email: "leak@example.com")
    ActiveRecord::Base.connection.disable_referential_integrity do
      Platform::Session.where(platform_user_id: leaked.select(:id)).delete_all
      Platform::EmailCode.where(user_id: leaked.select(:id)).delete_all
      Platform::Membership.where(platform_user_id: leaked.select(:id)).delete_all
      Platform::Organization.where(slug: "leakcp").delete_all
      leaked.delete_all
    end
  end

  test "every primary table is a fixture table or is cleaned, derived at runtime" do
    fixture_tables = @loaded_fixtures.values.map(&:table_name)
    internal = %w[schema_migrations ar_internal_metadata]

    assert_equal ActiveRecord::Base.connection.tables.sort, (fixture_tables + control_plane_tables_without_fixture + internal).uniq.sort
    assert_includes control_plane_tables_without_fixture, "platform_sessions"
  end
end
