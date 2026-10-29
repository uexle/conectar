require "test_helper"

class Organizations::Model::Entry::ChoicesTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg", "otherorg", "fileorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg fileorg ]).delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "linked extras recut owned junction rows" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients(owned_doctors: true)
      junction.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
      publish(junction.reload)

      doctor_class = Organizations::Model::Entry.for(doctors.reload)
      patient_class = Organizations::Model::Entry.for(patients)
      junction_class = Organizations::Model::Entry.for(junction)
      owner = Organizations::User.order(:id).first
      member = reader(junction)
      doctor = doctor_class.create!
      mine = patient_class.create!
      theirs = patient_class.create!
      rule = doctor_class.link_rules.first
      this_col, other_col = doctor_class.junction_columns(rule)
      visible = junction_class.create!(this_col => doctor.id, other_col => mine.id, owned_by_id: member.id)
      hidden = junction_class.create!(this_col => doctor.id, other_col => theirs.id, owned_by_id: owner.id)

      found = doctor_class.linked_choices(rule, actor: member, record: doctor)
      assert_equal [ visible.id ], found.pluck(:id)
      assert_not_includes found.pluck(:id), hidden.id
    end
  end

  test "a one-to-one does not offer a target a record in the trash still holds, nor a target in the trash" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = publish_named("Customer", "customers")
      doctors = project.models.create!(name: "Doctor", identifier: "doctors")
      doctors.model_attributes.create!(
        name: "Badge", identifier: "badge", kind: "relation", cardinality: "one_to_one", related_model: customers
      )
      doctor_class = Organizations::Model::Entry.for(publish(doctors))
      customer_class = Organizations::Model::Entry.for(customers.reload)
      held, free, gone = 3.times.map { customer_class.create! }
      assert doctor_class.create!(badge_id: held.id).discard
      assert gone.discard
      actor = Organizations::User.order(:id).first
      rule = doctor_class.catalog_rule_for("badge")

      assert_equal [ free.id ], doctor_class.search_choices(rule, actor:, record: doctor_class.new).map(&:id)
      assert_not doctor_class.allows_relation_id?(rule, held.id, actor:, record: doctor_class.new)
    end
  end

  test "search_choices limits and filters by id" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = publish_named("Customer", "customers")
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation",
        cardinality: "n_to_one", related_model: customers, required: true
      )
      publish(orders)
      customer_class = Organizations::Model::Entry.for(customers)
      order_class = Organizations::Model::Entry.for(orders)
      actor = Organizations::User.order(:id).first
      first = customer_class.create!
      customer_class.create!
      rule = order_class.catalog_rule_for("customer_id")
      found = order_class.search_choices(rule, actor:, record: order_class.new, q: first.id.to_s)

      assert_equal [ first.id ], found.pluck(:id)
    end
  end
end
