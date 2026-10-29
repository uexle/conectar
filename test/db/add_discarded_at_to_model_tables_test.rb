require "test_helper"
require Rails.root.join("db/tenants_migrate/20261029120000_add_discarded_at_to_model_tables")

class AddDiscardedAtToModelTablesTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "adds the trash column to every published table without it, junctions included, and runs again" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      doctors, patients, junction, = publish_doctors_patients
      draft = project.models.create!(name: "Draft", identifier: "drafts")
      tables = [ notes, doctors, patients, junction ].map(&:physical_table_name)
      tables.each { |table| connection.remove_column(table, :discarded_at) }

      2.times { migrate }

      tables.each do |table|
        assert connection.column_exists?(table, :discarded_at), table
        assert connection.index_exists?(table, :discarded_at), table
      end
      assert_not connection.table_exists?(draft.assigned_table_name)
      assert_not notes.reload.unpublished_changes?
      assert_not junction.reload.unpublished_changes?
    end
  end

  private
  def connection = Tenancy::Record.connection

  def migrate
    ActiveRecord::Migration.suppress_messages { AddDiscardedAtToModelTables.new.exec_migration(Tenancy::Record.lease_connection, :up) }
    connection.schema_cache.clear!
  end
end
