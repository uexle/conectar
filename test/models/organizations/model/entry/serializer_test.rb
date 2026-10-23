require "test_helper"

class Organizations::Model::Entry::SerializerTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  URL_OPTIONS = { host: "serialorg.example.test", protocol: "https" }.freeze

  setup do
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("serialorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Serial Org"
      )
    end
  end

  teardown do
    destroy_tenant "serialorg"
    Platform::Organization.where(slug: "serialorg").delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "serializes id timestamps and every scalar kind in catalog order" do
    Tenancy::Record.with_tenant("serialorg") do
      klass = Organizations::Model::Entry.for(publish_kinds)
      record = klass.create!(
        title: "Hello", amount: 3, price: BigDecimal("12.50"), active: true,
        due_on: Date.new(2026, 10, 22), starts_at: Time.utc(2026, 10, 22, 13, 30, 5), status: "open"
      )

      data = serializer(klass).record(record)

      assert_equal %w[ id created_at updated_at title amount price active due_on starts_at status ], data.keys
      assert_equal record.id, data["id"]
      assert_equal record.created_at.utc.iso8601, data["created_at"]
      assert_equal record.updated_at.utc.iso8601, data["updated_at"]
      assert_equal "Hello", data["title"]
      assert_equal 3, data["amount"]
      assert_equal "12.5", data["price"]
      assert_equal true, data["active"]
      assert_equal "2026-10-22", data["due_on"]
      assert_equal "2026-10-22T13:30:05Z", data["starts_at"]
      assert_equal "open", data["status"]
    end
  end

  test "keeps blank scalars as nil and a decimal nil stays nil" do
    Tenancy::Record.with_tenant("serialorg") do
      klass = Organizations::Model::Entry.for(publish_kinds)
      data = serializer(klass).record(klass.create!(title: "Blank"))

      assert_nil data["amount"]
      assert_nil data["price"]
      assert_nil data["active"]
      assert_nil data["due_on"]
      assert_nil data["starts_at"]
      assert_nil data["status"]
    end
  end

  test "serializes an attached file with the caller host and protocol and a missing one as nil" do
    Tenancy::Record.with_tenant("serialorg") do
      model = project.models.create!(name: "Asset", identifier: "assets")
      model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      klass = Organizations::Model::Entry.for(publish(model))
      empty = klass.create!
      record = klass.new
      record.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      record.save!

      assert_nil serializer(klass).record(empty)["photo"]
      photo = serializer(klass).record(record)["photo"]
      assert_equal %w[ filename content_type byte_size url ], photo.keys
      assert_equal "photo.png", photo["filename"]
      assert_equal "image/png", photo["content_type"]
      assert_equal record.photo.byte_size, photo["byte_size"]
      assert photo["url"].start_with?("https://serialorg.example.test/rails/active_storage/blobs/")
    end
  end

  test "serializes N:1 and 1:1 as identifier_id and N:N as identifier_ids" do
    Tenancy::Record.with_tenant("serialorg") do
      doctors, customers, patients = publish_relations
      klass = Organizations::Model::Entry.for(doctors)
      customer_class = Organizations::Model::Entry.for(customers)
      patient_class = Organizations::Model::Entry.for(patients)
      customer = customer_class.create!
      badge = customer_class.create!
      first, second = patient_class.create!, patient_class.create!
      record = klass.create!(customer_id: customer.id, badge_id: badge.id)
      record.replace_links!(klass.link_rules.first, [ first.id, second.id ], actor: owner)

      data = serializer(klass).record(record)

      assert_equal %w[ id created_at updated_at customer_id badge_id patients_ids ], data.keys
      assert_equal customer.id, data["customer_id"]
      assert_equal badge.id, data["badge_id"]
      assert_equal [ first.id, second.id ], data["patients_ids"].sort
    end
  end

  test "adds owned_by_id only on an owned model" do
    Tenancy::Record.with_tenant("serialorg") do
      owned = project.models.create!(name: "Mine", identifier: "mines", owned: true)
      owned.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      owned_class = Organizations::Model::Entry.for(publish(owned))
      plain_class = Organizations::Model::Entry.for(publish_kinds)

      owned_data = serializer(owned_class).record(owned_class.create!(title: "One", owned_by_id: owner.id))
      plain_data = serializer(plain_class).record(plain_class.create!(title: "Two"))

      assert_equal owner.id, owned_data["owned_by_id"]
      assert_equal "owned_by_id", owned_data.keys.last
      assert_not plain_data.key?("owned_by_id")
    end
  end

  test "a collection loads the N:N ids in one query per relation and matches record by record" do
    Tenancy::Record.with_tenant("serialorg") do
      doctors, customers, patients = publish_relations
      klass = Organizations::Model::Entry.for(doctors)
      customer_class = Organizations::Model::Entry.for(customers)
      patient_class = Organizations::Model::Entry.for(patients)
      rule = klass.link_rules.first
      rows = Array.new(3) do |index|
        record = klass.create!(customer_id: customer_class.create!.id)
        record.replace_links!(rule, Array.new(index) { patient_class.create!.id }, actor: owner)
        record
      end
      rows = klass.where(id: rows.map(&:id)).order(:id).to_a
      single = rows.map { |record| serializer(klass).record(record) }

      assert_equal single, serializer(klass).collection(rows)
      assert_equal [], serializer(klass).collection([])
      # Junções numa carga (modelos, atributos, ligações) e um pluck por relação: o mesmo para 1 ou 3 linhas.
      assert_queries_count(4) { serializer(klass).collection(rows.first(1)) }
      assert_queries_count(4) { serializer(klass).collection(rows) }
    end
  end

  private
  def serializer(klass)
    Organizations::Model::Entry::Serializer.new(klass, url_options: URL_OPTIONS)
  end

  def project
    Organizations::Project.order(:id).first
  end

  def owner
    Organizations::User.order(:id).first
  end

  def publish(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end

  def publish_kinds
    model = project.models.create!(name: "Kind", identifier: "kinds")
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
    model.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
    model.model_attributes.create!(name: "Price", identifier: "price", kind: "decimal")
    model.model_attributes.create!(name: "Active", identifier: "active", kind: "boolean")
    model.model_attributes.create!(name: "Due on", identifier: "due_on", kind: "date")
    model.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
    publish(model)
  end

  def publish_relations
    customers = publish(project.models.create!(name: "Customer", identifier: "customers"))
    patients = publish(project.models.create!(name: "Patient", identifier: "patients"))
    doctors = project.models.create!(name: "Doctor", identifier: "doctors")
    doctors.model_attributes.create!(
      name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one", related_model: customers
    )
    doctors.model_attributes.create!(
      name: "Badge", identifier: "badge", kind: "relation", cardinality: "one_to_one", related_model: customers
    )
    assert doctors.model_attributes.new(
      name: "Patients", identifier: "patients", kind: "relation", cardinality: "n_to_n", related_model: patients
    ).save_with_junction
    [ publish(doctors), customers, patients ]
  end
end
