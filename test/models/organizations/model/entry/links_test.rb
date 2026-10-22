require "test_helper"

class Organizations::Model::Entry::LinksTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg", "otherorg", "fileorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg fileorg ]).delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "syncs a many-to-many without extras and skips when the junction has extras" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, _relation = publish_doctors_patients
      doctor_class = Organizations::Model::Entry.for(doctors)
      patient_class = Organizations::Model::Entry.for(patients)
      junction_class = Organizations::Model::Entry.for(junction)
      actor = Organizations::User.order(:id).first
      doctor = doctor_class.create!
      first_patient = patient_class.create!
      second_patient = patient_class.create!
      rule = doctor_class.link_rules.first
      assert_equal patients, doctor_class.link_target_model(rule)

      this_col, other_col = doctor_class.junction_columns(rule)
      assert doctor.replace_links!(rule, [ first_patient.id, second_patient.id ], actor:)
      assert_equal 2, junction_class.where(this_col => doctor.id).count

      assert doctor.replace_links!(rule, [ first_patient.id ], actor:)
      assert_equal [ first_patient.id ], junction_class.where(this_col => doctor.id).pluck(other_col)

      junction.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
      publish(junction.reload)
      doctor_class = Organizations::Model::Entry.for(doctors.reload)
      rule = doctor_class.link_rules.first
      assert doctor_class.junction_has_extras?(rule)
      assert_equal junction, doctor_class.link_target_model(rule)
      assert doctor.replace_links!(rule, [ second_patient.id ], actor:)
      assert_equal [ first_patient.id ], Organizations::Model::Entry.for(junction).where(this_col => doctor.id).pluck(other_col)
    end
  end

  test "replace_links keeps targets the actor cannot read" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients(owned_patients: true)
      doctor_class = Organizations::Model::Entry.for(doctors)
      patient_class = Organizations::Model::Entry.for(patients)
      junction_class = Organizations::Model::Entry.for(junction)
      owner = Organizations::User.order(:id).first
      member = reader(patients)
      doctor = doctor_class.create!
      visible = patient_class.create!(owned_by_id: member.id)
      hidden = patient_class.create!(owned_by_id: owner.id)
      rule = doctor_class.link_rules.first
      this_col, other_col = doctor_class.junction_columns(rule)

      assert doctor.replace_links!(rule, [ visible.id, hidden.id ], actor: owner)
      assert doctor.replace_links!(rule, [ visible.id ], actor: member)
      assert_equal [ hidden.id, visible.id ].sort, junction_class.where(this_col => doctor.id).pluck(other_col).sort

      assert doctor.remove_links!(rule, [ hidden.id ], actor: member)
      assert_equal [ hidden.id, visible.id ].sort, junction_class.where(this_col => doctor.id).pluck(other_col).sort
    end
  end
end
