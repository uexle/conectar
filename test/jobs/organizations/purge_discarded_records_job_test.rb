require "test_helper"

class Organizations::PurgeDiscardedRecordsJobTest < ActiveJob::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "deletes for good what has been in the trash for more than 30 days, the record pointing before its target" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = publish_named("Customer", "customers")
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation",
        cardinality: "n_to_one", related_model: customers, required: true
      )
      publish(orders)
      customer_class = Organizations::Model::Entry.for(customers.reload)
      order_class = Organizations::Model::Entry.for(orders)
      old_customer, recent_customer, live_customer = 3.times.map { customer_class.create! }
      old_order = order_class.create!(customer_id: old_customer.id)

      travel_to 32.days.ago do
        assert old_order.discard
      end
      travel_to 31.days.ago do
        assert old_customer.discard
      end
      travel_to 29.days.ago do
        assert recent_customer.discard
      end

      deleted = []
      ActiveSupport::Notifications.subscribed(->(*, payload) { deleted << payload[:sql][/\ADELETE FROM "(\w+)"/, 1] }, "sql.active_record") do
        Organizations::PurgeDiscardedRecordsJob.perform_now
      end

      assert_equal [ orders.physical_table_name, customers.physical_table_name ], deleted.compact.grep(/\Ap\d+_/)
      assert_empty order_class.with_discarded
      assert_equal [ recent_customer.id, live_customer.id ], customer_class.with_discarded.order(:id).pluck(:id)
      assert customer_class.discarded.exists?(recent_customer.id)
    end
  end

  test "lets go of the files only when the record is purged" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      klass = Organizations::Model::Entry.for(publish_photos)
      record = klass.new
      record.photo.attach(io: StringIO.new(mini_png), filename: "a.png", content_type: "image/png", key: "modelorg/#{SecureRandom.hex(8)}")
      record.save!
      assert record.discard

      Organizations::PurgeDiscardedRecordsJob.perform_now
      assert_equal 1, ActiveStorage::Attachment.where(record_type: klass.name, record_id: record.id).count

      travel 31.days do
        Organizations::PurgeDiscardedRecordsJob.perform_now
      end
      assert_equal 0, ActiveStorage::Attachment.where(record_type: klass.name, record_id: record.id).count
      assert_empty klass.with_discarded
    end
  end

  test "is registered as a recurring task in production" do
    command = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true).dig("production", "purge_organizations_discarded_records", "command")
    assert_match(/\ATenancy::Record\.with_each_tenant \{ Organizations::PurgeDiscardedRecordsJob\.perform_later \}\z/, command)
  end
end
