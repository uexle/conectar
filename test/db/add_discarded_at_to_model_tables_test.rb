require "test_helper"

class AddDiscardedAtToModelTablesTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  VERSION = "20261029120000".freeze

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "the rake path adds the trash column to every published table without it, junctions included, and runs again" do
    seed_tenant
    tables, models = Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      doctors, patients, junction, = publish_doctors_patients
      draft = project.models.create!(name: "Draft", identifier: "drafts")
      tables = [ notes, doctors, patients, junction ].map(&:physical_table_name)
      tables.each { |table| connection.remove_column(table, :discarded_at) }
      [ tables, { notes: notes.id, junction: junction.id, draft: draft.assigned_table_name } ]
    end

    # As `bin/rails db:migrate` does it: a connection of its own, no current tenant.
    2.times do
      Tenancy::Record.with_tenant("modelorg") { connection.execute("DELETE FROM schema_migrations WHERE version = '#{VERSION}'") }
      Tenancy::Record.without_tenant do
        ActiveRecord::Migration.suppress_messages do
          ActiveRecord::Tenanted::DatabaseTasks.new(Tenancy::Record.tenanted_root_config).migrate_tenant("modelorg")
        end
      end
    end

    Tenancy::Record.with_tenant("modelorg") do
      connection.schema_cache.clear!
      tables.each do |table|
        assert connection.column_exists?(table, :discarded_at), table
        assert connection.index_exists?(table, :discarded_at), table
      end
      assert_not connection.table_exists?(models[:draft])
      assert_not Organizations::Model.find(models[:notes]).unpublished_changes?
      assert_not Organizations::Model.find(models[:junction]).unpublished_changes?
    end
  end

  private
  def connection = Tenancy::Record.connection
end
