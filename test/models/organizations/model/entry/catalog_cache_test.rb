require "test_helper"

class Organizations::Model::Entry::CatalogCacheTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "cacheorg", "cacheother"
    Platform::Organization.where(slug: %w[ cacheorg cacheother ]).delete_all
  end

  test "a hit with an unchanged catalog does not query and returns the same class" do
    seed_tenant("cacheorg")

    Tenancy::Record.with_tenant("cacheorg") do
      notes = publish_notes
      first = Organizations::Model::Entry.for(notes)

      assert_queries_count(0) { assert_same first, Organizations::Model::Entry.for(notes) }
      assert_same first, Organizations::Model::Entry.for(Organizations::Model.find(notes.id))
    end
  end

  test "publishing builds a new class and readers holding the previous one keep it" do
    seed_tenant("cacheorg")

    Tenancy::Record.with_tenant("cacheorg") do
      notes = publish_notes
      before = Organizations::Model::Entry.for(notes)
      row = before.create!(title: "kept")

      notes.model_attributes.create!(name: "Extra", identifier: "extra", kind: "text")
      publish(notes)
      after = Organizations::Model::Entry.for(notes)

      assert_not_same before, after
      assert_not_includes before.column_names, "extra"
      assert_includes after.column_names, "extra"
      assert_equal before.name, after.name
      assert_same after, Organizations::Model::Entry.const_get(after.name.demodulize, false)
      assert_equal "kept", before.find(row.id).title
      assert_equal 1, cached_classes("cacheorg")
    end
  end

  test "a model loaded before the publication does not roll the cache back" do
    seed_tenant("cacheorg")

    Tenancy::Record.with_tenant("cacheorg") do
      notes = publish_notes
      stale = Organizations::Model.find(notes.id)
      Organizations::Model::Entry.for(stale)
      notes.model_attributes.create!(name: "Extra", identifier: "extra", kind: "text")
      publish(notes)
      current = Organizations::Model::Entry.for(notes)

      assert_same current, Organizations::Model::Entry.for(stale)
      assert_includes Organizations::Model::Entry.for(stale).column_names, "extra"
      assert_equal 1, cached_classes("cacheorg")
    end
  end

  test "two tenants with the same model identifier do not share a class" do
    seed_tenant("cacheorg")
    seed_tenant("cacheother")

    mine = Tenancy::Record.with_tenant("cacheorg") { Organizations::Model::Entry.for(publish_notes) }
    other = Tenancy::Record.with_tenant("cacheother") { Organizations::Model::Entry.for(publish_notes) }

    assert_not_same mine, other
    assert_not_equal mine.name, other.name
    assert_equal 1, cached_classes("cacheorg")
    assert_equal 1, cached_classes("cacheother")
  end

  test "the version moves with a publication and with what the catalog reads, not with a draft" do
    seed_tenant("cacheorg")

    Tenancy::Record.with_tenant("cacheorg") do
      notes = publish_notes
      other = publish_named("Other", "others")
      version = -> { Organizations::Model.order(:id).pluck(:catalog_version) }
      published = version.call

      notes.model_attributes.create!(name: "Draft", identifier: "draft", kind: "text")
      assert_equal published, version.call

      status = notes.model_attributes.find_by!(identifier: "status")
      status.update!(enum_values: %w[ open closed archived ])
      assert_equal published.map(&:succ), version.call

      status.update!(name: "State")
      assert_equal published.map { |value| value + 2 }, version.call
      assert_equal "State", Organizations::Model::Entry.for(notes.reload).attribute_labels["status"]

      before = version.call
      other.update!(name: "Renamed")
      assert_equal before.map(&:succ), version.call

      before = version.call
      publish(notes)
      assert_equal before.map(&:succ), version.call
      assert_equal version.call.first, notes.reload.catalog_version
    end
  end

  test "a failed publication leaves the version alone" do
    seed_tenant("cacheorg")

    Tenancy::Record.with_tenant("cacheorg") do
      notes = publish_notes
      Organizations::Model::Entry.for(notes).create!(title: "no status")
      notes.model_attributes.find_by!(identifier: "status").update!(required: true)
      before = notes.reload.catalog_version
      notes.update_columns(publication_status: "publishing")

      assert_not notes.apply_publication!
      assert notes.reload.publication_error?
      assert_equal before, notes.catalog_version
    end
  end

  test "a model with a relation sees the new column of its target after the target is republished" do
    seed_tenant("cacheorg")

    Tenancy::Record.with_tenant("cacheorg") do
      customers = publish_named("Customer", "customers")
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one", related_model: customers
      )
      publish(orders)
      order_class = Organizations::Model::Entry.for(orders)
      assert_not_includes order_class.reflect_on_association(:customer).klass.column_names, "nickname"

      customers.model_attributes.create!(name: "Nickname", identifier: "nickname", kind: "text")
      publish(customers)
      fresh = Organizations::Model::Entry.for(orders.reload)

      assert_not_same order_class, fresh
      assert_includes fresh.reflect_on_association(:customer).klass.column_names, "nickname"
    end
  end

  test "relations that point back or at themselves load" do
    seed_tenant("cacheorg")

    Tenancy::Record.with_tenant("cacheorg") do
      people = project.models.create!(name: "Person", identifier: "people")
      people.model_attributes.create!(
        name: "Manager", identifier: "manager", kind: "relation", cardinality: "n_to_one", related_model: people
      )
      publish(people)
      pets = project.models.create!(name: "Pet", identifier: "pets")
      pets.model_attributes.create!(
        name: "Owner", identifier: "owner", kind: "relation", cardinality: "n_to_one", related_model: people
      )
      publish(pets)
      people.model_attributes.create!(
        name: "Pet", identifier: "pet", kind: "relation", cardinality: "n_to_one", related_model: pets
      )
      publish(people)

      person_class = Organizations::Model::Entry.for(people.reload)
      pet_class = Organizations::Model::Entry.for(pets.reload)

      assert_same person_class, person_class.reflect_on_association(:manager).klass
      assert_same pet_class, person_class.reflect_on_association(:pet).klass
      assert_same person_class, pet_class.reflect_on_association(:owner).klass
    end
  end

  test "attachments keep resolving the class by name after a republication" do
    seed_tenant("cacheorg")

    Tenancy::Record.with_tenant("cacheorg") do
      assets = project.models.create!(name: "Asset", identifier: "assets")
      assets.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      publish(assets)
      owner = Organizations::User.order(:id).first
      row = Organizations::Model::Entry.for(assets).create!(photo: { io: StringIO.new(mini_png), filename: "a.png", content_type: "image/png" })

      assets.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      publish(assets)
      current = Organizations::Model::Entry.for(assets)
      attachment = ActiveStorage::Attachment.find_by!(record_id: row.id)

      assert_equal current.name, attachment.record_type
      assert_instance_of current, attachment.record
      assert_equal :ok, Organizations::Model::Entry.attachment_read_status(owner, attachment.blob)
    end
  end

  test "destroying a tenant drops its classes and a new tenant with the same slug starts clean" do
    seed_tenant("cacheorg")

    old = Tenancy::Record.with_tenant("cacheorg") { Organizations::Model::Entry.for(publish_notes) }
    name = old.name.demodulize
    assert_equal 1, cached_classes("cacheorg")

    destroy_tenant "cacheorg"

    assert_equal 0, cached_classes("cacheorg")
    assert_not Organizations::Model::Entry.const_defined?(name, false)

    seed_tenant("cacheorg")
    fresh = Tenancy::Record.with_tenant("cacheorg") do
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Body", identifier: "body", kind: "text")
      Organizations::Model::Entry.for(publish(model))
    end

    assert_not_same old, fresh
    assert_includes fresh.column_names, "body"
  end

  test "a publication while another thread reads never breaks a read or changes a class already read" do
    seed_tenant("cacheorg")
    model_id = Tenancy::Record.with_tenant("cacheorg") { publish_notes.id }
    roles = Queue.new
    roles << :publisher << :reader
    reading = Queue.new
    published = Queue.new
    seen = {}
    mixed = []

    outcomes = concurrently(2) do
      Tenancy::Record.with_tenant("cacheorg") do
        if roles.pop == :publisher
          reading.pop
          model = Organizations::Model.find(model_id)
          model.model_attributes.create!(name: "Extra", identifier: "extra", kind: "text")
          assert model.publish_later
          model.apply_publication!
          published << true
        else
          deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 30
          sees_new = false
          until sees_new && published.size.positive?
            raise "the reader never saw the new version" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

            klass = Organizations::Model::Entry.for(Organizations::Model.find(model_id))
            klass.limit(1).to_a
            snapshot = [ klass.column_names, klass.attribute_labels.keys, klass.catalog_rules.map { |rule| rule[:column] } ]
            mixed << snapshot unless snapshot.map { |names| names.include?("extra") }.uniq.size == 1
            # A class already read never changes: the same object shows the same catalog every time.
            mixed << snapshot if seen.fetch(klass.object_id, snapshot) != snapshot
            seen[klass.object_id] = snapshot
            sees_new ||= snapshot.first.include?("extra")
            reading << true if reading.empty?
            sleep 0.002 # leaves the writer room: a hot read loop starves the publication
          end
        end
        :done
      end
    end

    assert_equal %i[ done done ], outcomes
    assert_empty mixed, "a read saw a class that mixes two catalogs or that changed after it was read"
    assert_operator seen.size, :>=, 2
  end

  private
  def cached_classes(tenant)
    Organizations::Model::Entry::CatalogCache.instance_variable_get(:@classes).keys.count { |key| key.first == tenant }
  end

  def seed_tenant(slug)
    creator = platform_users(:one)
    Tenancy::Record.create_tenant(slug) do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Cache Org"
      )
    end
  end

  def project
    Organizations::Project.order(:id).first
  end

  def publish(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
    assert model.publication_published?
    model
  end

  def publish_notes
    model = project.models.create!(name: "Note", identifier: "notes")
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
    publish(model)
  end

  def publish_named(name, identifier)
    publish(project.models.create!(name:, identifier:))
  end

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end
end
