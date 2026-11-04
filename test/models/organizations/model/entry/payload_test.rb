require "test_helper"
require "turbo/broadcastable/test_helper"

class Organizations::Model::Entry::PayloadTest < ActiveSupport::TestCase
  include EntryTestHelper
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg", "otherorg", "fileorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg fileorg ]).delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "persist_payload signals one refresh to the grid when it saves, none when it fails" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      klass = Organizations::Model::Entry.for(notes)
      actor = Organizations::User.order(:id).first
      stream = Organizations::Model.stream_name(notes.id, :records)

      assert_no_turbo_stream_broadcasts(stream) do
        perform_enqueued_jobs { assert_not klass.new.persist_payload({ "title" => "" }, actor:, create: true) }
      end
      note = klass.new
      assert_turbo_stream_broadcasts(stream, count: 1) do
        perform_enqueued_jobs { assert note.persist_payload({ "title" => "Hello" }, actor:, create: true) }
      end
      assert_turbo_stream_broadcasts(stream, count: 1) do
        perform_enqueued_jobs { assert note.persist_payload({ "amount" => "2" }, actor:, create: false) }
      end
    end
  end

  test "persist_payload silent drops an invisible foreign key and strict rejects it" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = project.models.create!(name: "Customer", identifier: "customers", owned: true)
      publish(customers)
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation",
        cardinality: "n_to_one", related_model: customers, required: true
      )
      publish(orders)

      customer_class = Organizations::Model::Entry.for(customers)
      order_class = Organizations::Model::Entry.for(orders)
      owner = Organizations::User.order(:id).first
      member = reader(customers)
      role = Organizations::Role.create!(name: "Order clerk")
      role.permissions.create!(project: project.identifier, resource: "orders", action: "manage", scope: "own")
      group = Organizations::Group.create!(name: "Order clerks")
      group.group_roles.create!(role:)
      member.memberships.create!(group:)
      hidden = customer_class.create!(owned_by_id: owner.id)

      rejected = order_class.new
      assert_not rejected.persist_payload(
        { "customer" => hidden.id },
        actor: member, create: true, relations: :strict, values: :json
      )
      assert rejected.errors.of_kind?(:customer_id, :invalid)
      assert_equal 0, order_class.count

      dropped = order_class.new
      assert_not dropped.persist_payload(
        { "customer_id" => hidden.id },
        actor: member, create: true, relations: :silent
      )
      assert_not dropped.errors.of_kind?(:customer_id, :invalid)
      assert_equal 0, order_class.count
    end
  end

  test "json persist rejects boolean strings file strings and owned_by_id on patch" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      flags = project.models.create!(name: "Flag", identifier: "flags")
      flags.model_attributes.create!(name: "On", identifier: "on", kind: "boolean")
      publish(flags)
      notes = publish_notes(owned: true)
      assets = publish_photos
      actor = Organizations::User.order(:id).first
      other = reader(notes)

      flag = Organizations::Model::Entry.for(flags).new
      assert_not flag.persist_payload({ "on" => "false" }, actor:, create: true, relations: :strict, values: :json)
      assert flag.errors.of_kind?(:on, :invalid)

      asset = Organizations::Model::Entry.for(assets).new
      assert_not asset.persist_payload({ "photo" => "signed-id" }, actor:, create: true, relations: :strict, values: :json)
      assert asset.errors.of_kind?(:photo, :invalid)

      huge = { "filename" => "huge.png", "content_type" => "image/png", "data" => Base64.strict_encode64("x" * (Organizations::Model::Entry::FILE_MAX_BYTES + 1)) }
      heavy = Organizations::Model::Entry.for(assets).new
      assert_not heavy.persist_payload({ "photo" => huge }, actor:, create: true, relations: :strict, values: :json)
      assert heavy.errors.of_kind?(:photo, :file_too_large)

      klass = Organizations::Model::Entry.for(notes)
      row = klass.create!(title: "Mine", status: "open", owned_by_id: other.id)
      assert row.persist_payload({ "owned_by_id" => actor.id, "title" => "Mine" }, actor: other, create: false, values: :json)
      assert_equal other.id, row.reload.owned_by_id
    end
  end

  test "rejects oversized files on the standard plan" do
    Platform::Organization.create!(
      name: "Acme",
      slug: "modelorg",
      created_by: platform_users(:one),
      plan: "standard",
      status: "success"
    )
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      assets = publish_photos
      actor = Organizations::User.order(:id).first
      huge = {
        "filename" => "huge.png",
        "content_type" => "image/png",
        "data" => Base64.strict_encode64("x" * (Organizations::Model::Entry::FILE_MAX_BYTES + 1))
      }
      heavy = Organizations::Model::Entry.for(assets).new

      assert_not heavy.persist_payload({ "photo" => huge }, actor:, create: true, relations: :strict, values: :json)
      assert heavy.errors.of_kind?(:photo, :file_too_large)
    end
  ensure
    Platform::Organization.where(slug: "modelorg").delete_all
  end
end
