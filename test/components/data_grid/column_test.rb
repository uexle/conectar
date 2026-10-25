require "test_helper"

class DataGrid::ColumnTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "describes a model's records from its rules: id, attributes, N:N with the page's counts, then the owner" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      actor = Organizations::User.order(:id).first
      notes = Organizations::Model::Entry.for(publish_notes(owned: true))
      columns = DataGrid::Column.for_entry(notes, records: [], actor:)

      assert_equal %w[ id title status amount owned_by ], columns.map(&:key)
      assert_equal [ "ID", "Title", "Status", "Amount", notes.attribute_labels["owned_by"] ], columns.map(&:label)
      assert_equal %w[ hash text-aa list-bullets number-square-one user ], columns.map(&:icon)
      assert_equal [ true, true, true, true, false ], columns.map(&:sortable?)
      assert_equal [ false, false, false, true, false ], columns.map(&:numeric?)

      doctors, patients, = publish_doctors_patients
      doctor_class = Organizations::Model::Entry.for(doctors)
      doctor = doctor_class.create!
      patient_class = Organizations::Model::Entry.for(patients)
      doctor.replace_links!(doctor_class.link_rules.first, [ patient_class.create!.id ], actor:)
      links = DataGrid::Column.for_entry(doctor_class, records: [ doctor ], actor:).last

      assert_equal [ "patients", "arrows-left-right", false, true ], [ links.key, links.icon, links.sortable?, links.numeric? ]
      assert_equal({ doctor.id => 1 }, links.counts)
    end
  end
end
