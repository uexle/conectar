require "test_helper"

class Organizations::Model::Entry::SchemaTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg", "otherorg", "fileorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg fileorg ]).delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "listing catalog filters enum matches exact integers and counts links" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      klass = Organizations::Model::Entry.for(notes)
      actor = Organizations::User.order(:id).first
      klass.create!(title: "Three", status: "open", amount: 3, owned_by_id: actor.id)
      klass.create!(title: "Thirteen", status: "closed", amount: 13, owned_by_id: actor.id)

      assert_equal %w[ open closed ], klass.listing_catalog.filters["status"]
      assert_equal "enumeration", klass.listing_catalog.rule_for("status")[:kind]
      assert_includes klass.listing_catalog.columns, "owned_by"
      assert_equal "relation", klass.listing_catalog.rule_for("owned_by")[:kind]
      assert_includes klass.listing_catalog.includes, :owned_by
      assert_includes klass.listing_catalog.equals, "id"
      assert_includes klass.listing_catalog.equals, "amount"
      assert_equal %w[ Three ], klass.listing(q: "3").pluck(:title)
      assert_equal %w[ Three ], klass.listing(filter: "open").pluck(:title)

      doctors, patients, = publish_doctors_patients
      doctor_class = Organizations::Model::Entry.for(doctors)
      patient_class = Organizations::Model::Entry.for(patients)
      doctor = doctor_class.create!
      first = patient_class.create!
      second = patient_class.create!
      rule = doctor_class.link_rules.first
      assert doctor.replace_links!(rule, [ first.id, second.id ], actor:)
      assert_includes doctor_class.listing_catalog.columns, "patients"
      assert_not_includes doctor_class.listing_catalog.sorts, "patients"
      assert_equal "n_to_n", doctor_class.listing_catalog.rule_for("patients")[:cardinality]
      assert_equal 2, doctor_class.link_counts_for([ doctor ], rule, actor:)[doctor.id]
    end
  end
end
