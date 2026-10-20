require "test_helper"

class Organizations::ModelUniqueKeyTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "needs two distinct persistable attributes of the same model and no repeated set" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code = draft_orders
      photo = model.model_attributes.create!(name: "Photo", kind: "file")
      other = project.models.create!(name: "Other")
      stranger = other.model_attributes.create!(name: "Name", kind: "text")

      assert_not model.unique_keys.new(attribute_ids: [ company.id ]).valid?
      assert model.unique_keys.new(attribute_ids: [ company.id ]).tap(&:valid?).errors.of_kind?(:base, :too_few)
      assert model.unique_keys.new(attribute_ids: [ company.id, company.id ]).tap(&:valid?).errors.of_kind?(:base, :too_few)
      assert model.unique_keys.new(attribute_ids: [ company.id, photo.id ]).tap(&:valid?).errors.of_kind?(:base, :ineligible)
      assert model.unique_keys.new(attribute_ids: [ company.id, stranger.id ]).tap(&:valid?).errors.of_kind?(:base, :ineligible)

      key = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      assert_equal [ company.id, code.id ], key.reload.attribute_ids
      assert_equal "Company + Code", key.label
      assert model.unique_keys.new(attribute_ids: [ code.id, company.id ]).tap(&:valid?).errors.of_kind?(:base, :taken)
    end
  end

  test "a draft key can change its attributes and is deleted outright" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code, note = draft_orders
      key = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])

      assert key.update(attribute_ids: [ code.id, note.id ])
      assert_equal [ code.id, note.id ], key.reload.attribute_ids

      assert key.remove
      assert_not Organizations::ModelUniqueKey.exists?(key.id)
      assert_equal 0, Organizations::ModelUniqueKeyMember.count
    end
  end

  test "an attribute used by a key cannot be deleted until the key goes" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code = draft_orders
      key = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])

      assert_not company.destroy
      assert company.errors.of_kind?(:base, :unique_key_member)

      key.remove
      assert company.reload.destroy
    end
  end

  test "deleting a draft model takes its keys along" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code = draft_orders
      model.unique_keys.create!(attribute_ids: [ company.id, code.id ])

      assert model.remove
      assert_equal 0, Organizations::ModelUniqueKey.count
    end
  end

  test "the first publication creates the unique index and marks the key applied" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code = draft_orders
      key = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      assert model.unpublished_changes?

      publication = Organizations::Model::Publication.new(model)
      assert_includes publication.operations.map(&:description), "Create the unique key Company + Code"
      publish(model)

      index = Organizations::Model.connection.indexes(model.assigned_table_name).find { |item| item.name == key.index_name }
      assert index.unique
      assert_equal %w[ company code ], index.columns
      assert key.reload.applied?
      assert_not model.unpublished_changes?
    end
  end

  test "a key added to a published model is blocked by existing duplicates and applies once they are gone" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code = draft_orders
      publish(model)
      table = model.assigned_table_name
      connection = Organizations::Model.connection
      insert(table, company: "Acme", code: "A")
      insert(table, company: "Acme", code: "A")
      insert(table, company: "Acme", code: "A")
      insert(table, company: "Beta", code: "B")
      insert(table, company: "Beta", code: "B")
      insert(table, company: "Beta", code: nil)
      insert(table, company: "Beta", code: nil)
      insert(table, company: "Solo", code: "S")

      key = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      publication = Organizations::Model::Publication.new(model.reload)
      block = publication.blocks.sole
      assert_equal :duplicate_keys, block[:code]
      assert_equal 2, block[:count]
      assert_equal [ "Company + Code: Acme + A", "Company + Code: Beta + B" ], block[:sample]
      assert_match(/2 record groups already repeat/, publication.error_message)

      assert_not model.publish_later
      assert_not connection.index_name_exists?(table, key.index_name)

      connection.execute("DELETE FROM #{table} WHERE id IN (SELECT id FROM #{table} WHERE company = 'Acme' LIMIT 2)")
      connection.execute("DELETE FROM #{table} WHERE company = 'Beta' AND code = 'B' AND id = (SELECT MIN(id) FROM #{table} WHERE company = 'Beta' AND code = 'B')")
      publish(model.reload)
      assert connection.index_name_exists?(table, key.index_name)
      assert key.reload.applied?
    end
  end

  test "a key over a column that is still to be created has nothing to violate" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, = draft_orders
      publish(model)
      insert(model.assigned_table_name, company: "Acme", code: "A")
      insert(model.assigned_table_name, company: "Acme", code: "A")
      region = model.model_attributes.create!(name: "Region", kind: "text")

      key = model.unique_keys.create!(attribute_ids: [ company.id, region.id ])
      assert Organizations::Model::Publication.new(model.reload).valid?
      publish(model)
      assert key.reload.applied?
    end
  end

  test "removing an applied key is pending until the next publication drops the index" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code = draft_orders
      key = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      publish(model)
      connection = Organizations::Model.connection

      assert key.reload.remove
      assert key.reload.removal_pending?
      assert model.reload.unpublished_changes?
      assert_equal [ "Remove the unique key Company + Code" ], Organizations::Model::Publication.new(model).operations.map(&:description)
      assert connection.index_name_exists?(model.assigned_table_name, key.index_name)

      assert_not key.update(attribute_ids: [ company.id ])

      publish(model)
      assert_not connection.index_name_exists?(model.assigned_table_name, key.index_name)
      assert_not Organizations::ModelUniqueKey.exists?(key.id)
    end
  end

  test "the members of an applied key do not change" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code, note = draft_orders
      key = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      publish(model)

      assert_not key.reload.update(attribute_ids: [ company.id, note.id ])
      assert key.errors.of_kind?(:base, :immutable)
    end
  end

  test "a failed publication leaves neither the index nor the applied mark behind" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, company, code = draft_orders
      publish(model)
      key = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      assert model.publish_later

      failing_index = Organizations::Model::Publication::CreateUniqueKey
      original = failing_index.instance_method(:apply!)
      failing_index.define_method(:apply!) do
        original.bind_call(self)
        raise "forced failure"
      end
      begin
        assert_not model.apply_publication!
      ensure
        failing_index.define_method(:apply!, original)
      end

      assert_not Organizations::Model.connection.index_name_exists?(model.assigned_table_name, key.index_name)
      assert_not key.reload.applied?
      assert model.reload.publication_error?
    end
  end

  test "records refuse a repeated combination but ignore rows with an empty member" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      klass = published_entry_class
      klass.create!(company: "Acme", code: "A")

      repeated = klass.new(company: "Acme", code: "A")
      assert_not repeated.valid?
      assert repeated.errors.of_kind?(:base, :taken)
      assert_equal [ "A record with the same Company and Code already exists." ], repeated.errors.full_messages

      assert klass.new(company: "Acme", code: "B").valid?
      assert klass.new(company: "Beta", code: "A").valid?
      2.times { assert klass.create!(company: "Acme", code: nil) }
      2.times { assert klass.create!(company: nil, code: "A") }

      existing = klass.find_by!(company: "Acme", code: "A")
      assert existing.update(note: "same key, other field")
    end
  end

  test "a record that loses the race to the index gets the same error instead of a 500" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      klass = published_entry_class
      klass.create!(company: "Acme", code: "A")
      actor = Organizations::User.first

      raced = klass.new
      raced.define_singleton_method(:composite_keys) { }
      assert_not raced.persist_payload({ "company" => "Acme", "code" => "A" }, actor:, create: true, values: :json)
      assert raced.errors.of_kind?(:base, :taken)
      assert_equal 1, klass.count
    end
  end

  test "a simple unique column that loses the race is a taken error on that column" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model, = draft_orders
      model.model_attributes.create!(name: "Sku", kind: "text", unique: true)
      publish(model)
      klass = Organizations::Model::Entry.for(model)
      klass.create!(sku: "X")

      raced = klass.new
      raced.define_singleton_method(:validate_uniqueness) { |*| }
      assert_not raced.persist_payload({ "sku" => "X" }, actor: Organizations::User.first, create: true, values: :json)
      assert raced.errors.of_kind?(:sku, :taken)
    end
  end

  test "dropping the key frees the combination again" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      klass = published_entry_class
      klass.create!(company: "Acme", code: "A")
      key = Organizations::ModelUniqueKey.sole
      key.remove
      model = key.model.reload
      assert klass.new(company: "Acme", code: "A").invalid?

      publish(model)
      klass = Organizations::Model::Entry.for(model)
      assert klass.create!(company: "Acme", code: "A")
    end
  end

  private
  def seed_tenant
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("modelorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Model Org"
      )
    end
  end

  def project
    Organizations::Project.order(:id).first
  end

  def draft_orders
    model = project.models.create!(name: "Order", identifier: "orders")
    [ model, *%w[ Company Code Note ].map { |name| model.model_attributes.create!(name:, kind: "text") } ]
  end

  def published_entry_class
    model, company, code = draft_orders
    model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
    publish(model)
    Organizations::Model::Entry.for(model)
  end

  def publish(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
    assert model.publication_published?
  end

  def insert(table, company:, code:)
    connection = Organizations::Model.connection
    now = connection.quote(Time.current.utc.to_fs(:db))
    connection.execute(
      "INSERT INTO #{table} (company, code, created_at, updated_at) VALUES (#{connection.quote(company)}, #{connection.quote(code)}, #{now}, #{now})"
    )
  end
end
