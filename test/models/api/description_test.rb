require "test_helper"

class Api::DescriptionTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  URL_OPTIONS = { host: "modelorg.example.test", protocol: "https" }.freeze

  setup { seed_tenant }

  teardown do
    destroy_tenant "modelorg"
    Platform::Organization.where(slug: "modelorg").delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "lists only live models with some allowed action, by identifier" do
    Tenancy::Record.with_tenant("modelorg") do
      draft = project.models.create!(name: "Zeta", identifier: "zetas")
      publish(project.models.create!(name: "Beta", identifier: "betas"))
      publish(project.models.create!(name: "Alpha", identifier: "alphas"))
      reader = member_with(project.models.find_by!(identifier: "betas"), "read")

      assert_equal %w[ alphas betas ], description(owner).models.map { |model| model["identifier"] }
      assert_equal %w[ betas ], description(reader).models.map { |model| model["identifier"] }

      publish(draft)
      assert_equal %w[ alphas betas zetas ], description(owner).models.map { |model| model["identifier"] }
    end
  end

  test "a person outside the project gets no models and the api flag follows the api permission" do
    Tenancy::Record.with_tenant("modelorg") do
      publish_notes
      stranger = Organizations::User.create!(first_name: "No", last_name: "Body", email: "nobody@example.com", password: "password", skip_default_group: true)
      reader = member_with(project.models.find_by!(identifier: "notes"), "read")

      assert_equal [], description(stranger).models
      assert_not description(stranger).api?
      assert_not description(reader).api?
      assert_equal %w[ notes ], description(reader).models.map { |model| model["identifier"] }

      grant_api!(reader, %w[ read ])
      assert description(reader.reload).api?
    end
  end

  test "operations follow the allowed actions with real paths and success codes" do
    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      reader = member_with(notes, "read")
      base = "/api/projects/#{project.identifier}/notes"

      read_ops = description(reader).models.first["operations"]
      assert_equal [ [ "list", "GET", base, "read", 200 ], [ "show", "GET", "#{base}/{id}", "read", 200 ] ],
        read_ops.map { |op| op.values_at("name", "method", "path", "action", "status") }

      manager = member_with(notes, "manage")
      ops = description(manager).models.first["operations"]
      assert_equal [
        [ "list", "GET", base, "read", 200 ], [ "show", "GET", "#{base}/{id}", "read", 200 ],
        [ "create", "POST", base, "create", 201 ], [ "update", "PATCH", "#{base}/{id}", "update", 200 ],
        [ "delete", "DELETE", "#{base}/{id}", "delete", 204 ]
      ], ops.map { |op| op.values_at("name", "method", "path", "action", "status") }
    end
  end

  test "fields and unique keys match the discovery; draft attributes stay out" do
    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes
      key = notes.unique_keys.new
      key.members.build(model_attribute: notes.model_attributes.find_by!(identifier: "amount"))
      key.members.build(model_attribute: notes.model_attributes.find_by!(identifier: "status"))
      key.save!
      publish(notes.reload)
      notes.model_attributes.create!(name: "Later", identifier: "later", kind: "text")

      model = description(owner).models.first
      discovery = discovery_for(notes.reload)

      assert_equal %w[ title status amount ], model["attributes"].map { |attribute| attribute["identifier"] }
      model["attributes"].zip(discovery["attributes"]).each do |described, discovered|
        assert_equal discovered, described.slice(*discovered.keys)
      end
      assert_equal discovery["unique_keys"], model["unique_keys"]
      assert_equal [ { "attributes" => %w[ amount status ] } ], model["unique_keys"]
      assert_equal discovery.slice("identifier", "name", "owned", "junction"), model.slice("identifier", "name", "owned", "junction")
    end
  end

  test "formats declare the read and write keys of decimal, file and relations" do
    Tenancy::Record.with_tenant("modelorg") do
      doctors = publish_every_kind
      fields = description(owner).models.find { |model| model["identifier"] == doctors.identifier }["attributes"].index_by { |field| field["identifier"] }

      assert_equal({ "key" => "price", "format" => "decimal_string" }, fields["price"]["read"])
      assert_equal %w[ decimal_string number ], fields["price"]["write"]["formats"]
      assert_equal %w[ filename content_type byte_size url ], fields["photo"]["read"]["fields"]
      assert_equal 600, fields["photo"]["read"]["url_expires_in"]
      assert_equal %w[ filename content_type data ], fields["photo"]["write"]["fields"]
      assert_equal "base64", fields["photo"]["write"]["data"]
      assert_equal "customer_id", fields["customer"]["read"]["key"]
      assert_equal %w[ customer customer_id ], fields["customer"]["write"]["keys"]
      assert_equal "patients_ids", fields["patients"]["read"]["key"]
      assert_equal %w[ patients_ids ], fields["patients"]["write"]["keys"]
    end
  end

  test "example responses have the shape of a real serialized record and are deterministic" do
    Tenancy::Record.with_tenant("modelorg") do
      doctors = publish_every_kind
      klass = Organizations::Model::Entry.for(doctors)
      customer = Organizations::Model::Entry.for(project.models.find_by!(identifier: "customers")).create!
      patient = Organizations::Model::Entry.for(project.models.find_by!(identifier: "patients")).create!
      record = klass.new(
        title: "Real", amount: 3, price: BigDecimal("12.50"), active: false, due_on: Date.new(2026, 10, 22),
        starts_at: Time.utc(2026, 10, 22, 13, 30), status: "open", customer_id: customer.id, owned_by_id: owner.id
      )
      record.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      record.save!
      record.replace_links!(klass.link_rules.first, [ patient.id ], actor: owner)
      real = Organizations::Model::Entry::Serializer.new(klass, url_options: URL_OPTIONS).record(klass.find(record.id))

      travel_to Time.utc(2026, 11, 18, 12)
      ops = operations_for(doctors)
      example = ops["show"]["response"]["data"]

      assert_equal real.keys, example.keys
      real.each { |key, value| assert_equal json_type(value), json_type(example[key]), key }
      assert_equal real["photo"].keys, example["photo"].keys
      assert example["photo"]["url"].start_with?("https://modelorg.example.test/rails/active_storage/blobs/")
      assert_equal "19.9", example["price"]
      assert_equal example, ops["create"]["response"]["data"]
      assert_equal example, ops["update"]["response"]["data"]
      assert_equal operations_for(doctors), ops
      fields = description(owner).models.find { |model| model["identifier"] == "doctors" }["attributes"]
      fields.each { |field| assert example.key?(field["read"]["key"]), field["identifier"] }
    end
  end

  test "the list example is the paginated envelope and delete has no body" do
    Tenancy::Record.with_tenant("modelorg") do
      ops = operations_for(publish_notes)

      assert_equal({ "data" => [ ops["show"]["response"]["data"] ], "meta" => { "page" => 1, "per_page" => 25, "total" => 1 } },
        ops["list"]["response"])
      assert_nil ops["delete"]["response"]
      assert_nil ops["list"]["request"]
    end
  end

  test "example requests use the write keys and every value passes its kind's cast" do
    Tenancy::Record.with_tenant("modelorg") do
      doctors = publish_every_kind
      klass = Organizations::Model::Entry.for(doctors)
      ops = operations_for(doctors)
      body = ops["create"]["request"]["data"]

      assert_equal ops["create"]["request"], ops["update"]["request"]
      assert_equal %w[ title amount price active due_on starts_at status customer_id photo patients_ids ], body.keys
      klass.catalog_rules.each do |rule|
        next if rule[:kind] == "file"

        key = rule[:kind] == "relation" ? "#{rule[:identifier]}_id" : rule[:identifier]
        value = Organizations::AttributeKind.fetch(rule[:kind]).cast_json(body[key], required: rule[:required])
        assert_not value.is_a?(Symbol), "#{key}: #{value.inspect}"
      end
      assert_equal %w[ filename content_type data ], body["photo"].keys
      assert Base64.strict_decode64(body["photo"]["data"])
      assert_equal [ 1 ], body["patients_ids"]
      assert body.key?("title"), "required field in the create body"
    end
  end

  test "building only reads: no row, blob or attachment is written" do
    Tenancy::Record.with_tenant("modelorg") do
      doctors = publish_every_kind
      klass = Organizations::Model::Entry.for(doctors)

      assert_no_difference [ -> { klass.count }, -> { ActiveStorage::Blob.count }, -> { ActiveStorage::Attachment.count } ] do
        description(owner).models
      end
    end
  end

  test "queries do not grow with the number of models" do
    Tenancy::Record.with_tenant("modelorg") do
      publish_every_kind
      description(owner).models
      one = count_queries { description(owner).models }

      publish_notes
      publish(project.models.create!(name: "Extra", identifier: "extras"))
      description(owner).models
      many = count_queries { description(owner).models }

      assert_equal 6, description(owner).models.size
      assert_equal one, many
    end
  end

  private
  def description(user)
    Api::Description.new(project, user, url_options: URL_OPTIONS)
  end

  def owner
    Organizations::User.order(:id).first
  end

  def operations_for(model)
    description(owner).models.find { |described| described["identifier"] == model.identifier }["operations"].index_by { |op| op["name"] }
  end

  def member_with(model, action)
    role = Organizations::Role.create!(name: "#{model.name} #{action} #{SecureRandom.hex(2)}")
    role.permissions.create!(project: project.identifier, resource: model.identifier, action:, scope: "all")
    group = Organizations::Group.create!(name: "#{model.name} #{action} #{SecureRandom.hex(2)}")
    group.group_roles.create!(role:)
    user = Organizations::User.create!(
      first_name: "Mem", last_name: "Ber", email: "#{action}-#{SecureRandom.hex(2)}@example.com", password: "password",
      skip_default_group: true
    )
    user.memberships.create!(group:)
    user
  end

  def grant_api!(user, actions)
    role = Organizations::Role.create!(name: "Api #{SecureRandom.hex(2)}")
    actions.each { |action| role.permissions.create!(project: "*", resource: "api", action:, scope: "all") }
    group = Organizations::Group.create!(name: "Api #{SecureRandom.hex(2)}")
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
  end

  # Customers and patients (targets), and an owned "doctors" model with one attribute of every kind.
  def publish_every_kind
    customers = publish(project.models.create!(name: "Customer", identifier: "customers"))
    patients = publish(project.models.create!(name: "Patient", identifier: "patients"))
    doctors = project.models.create!(name: "Doctor", identifier: "doctors", owned: true)
    doctors.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true)
    doctors.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
    doctors.model_attributes.create!(name: "Price", identifier: "price", kind: "decimal")
    doctors.model_attributes.create!(name: "Active", identifier: "active", kind: "boolean")
    doctors.model_attributes.create!(name: "Due on", identifier: "due_on", kind: "date")
    doctors.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
    doctors.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
    doctors.model_attributes.create!(name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one", related_model: customers)
    doctors.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
    assert doctors.model_attributes.new(
      name: "Patients", identifier: "patients", kind: "relation", cardinality: "n_to_n", related_model: patients
    ).save_with_junction
    publish(doctors)
  end

  # The discovery JSON (Api::ProjectsController#show) of one model, as the API would answer it.
  def discovery_for(model)
    controller = Api::ProjectsController.new
    model = Organizations::Model.includes(model_attributes: [ :related_model, :junction_model ], unique_keys: { members: :model_attribute }).find(model.id)
    controller.send(:serialized_model, model)
  end

  def json_type(value)
    case value
    when nil then "null"
    when String then "string"
    when Integer, Float then "number"
    when true, false then "boolean"
    when Array then value.all?(Integer) ? "integer_array" : "array"
    when Hash then "object"
    end
  end

  def count_queries(&block)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:cached] || payload[:name].in?(%w[ SCHEMA TRANSACTION ]) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end
end
