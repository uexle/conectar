require "test_helper"
require "turbo/broadcastable/test_helper"

class Api::RecordsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_api_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "creates lists shows patches and deletes published records" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    headers = owner_headers

    post records_path(project, "notes"), params: { data: { title: "Hello", status: "open", amount: 2 } }, headers: headers, as: :json
    assert_response :created
    assert_equal "Hello", json_data["title"]
    assert_equal "open", json_data["status"]
    assert_equal 2, json_data["amount"]
    id = json_data["id"]

    get records_path(project, "notes"), headers: headers, as: :json
    assert_response :success
    assert_equal 1, json_data.length
    assert_equal 1, response.parsed_body.dig("meta", "total")
    assert_equal 1, response.parsed_body.dig("meta", "page")
    assert_equal 25, response.parsed_body.dig("meta", "per_page")

    get records_path(project, "notes", id), headers: headers, as: :json
    assert_response :success
    assert_equal "Hello", json_data["title"]

    patch records_path(project, "notes", id), params: { data: { title: "Later" } }, headers: headers, as: :json
    assert_response :success
    assert_equal "Later", json_data["title"]
    assert_equal "open", json_data["status"]

    delete records_path(project, "notes", id), headers: headers, as: :json
    assert_response :no_content
  end

  test "every API write signals one refresh to the model's grid" do
    project = seeded_project
    notes = Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    stream = Tenancy::Record.with_tenant("acme") { Organizations::Model.stream_name(notes.id, :records) }
    headers = owner_headers

    assert_turbo_stream_broadcasts(stream, count: 1) do
      perform_enqueued_jobs { post records_path(project, "notes"), params: { data: { title: "Hello" } }, headers:, as: :json }
    end
    id = json_data["id"]
    assert_turbo_stream_broadcasts(stream, count: 1) do
      perform_enqueued_jobs { patch records_path(project, "notes", id), params: { data: { title: "Later" } }, headers:, as: :json }
    end
    assert_turbo_stream_broadcasts(stream, count: 1) do
      perform_enqueued_jobs { delete records_path(project, "notes", id), headers:, as: :json }
    end
  end

  test "DELETE sends the record to the trash, out of every read, and its value stays taken" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    headers = owner_headers

    post records_path(project, "notes"), params: { data: { title: "Hello", status: "open" } }, headers: headers, as: :json
    id = json_data["id"]

    delete records_path(project, "notes", id), headers: headers, as: :json
    assert_response :no_content
    assert Tenancy::Record.with_tenant("acme") { notes_class(project).discarded.exists?(id) }

    get records_path(project, "notes", id), headers: headers, as: :json
    assert_response :not_found
    patch records_path(project, "notes", id), params: { data: { title: "Back" } }, headers: headers, as: :json
    assert_response :not_found
    delete records_path(project, "notes", id), headers: headers, as: :json
    assert_response :not_found

    get records_path(project, "notes"), headers: headers, as: :json
    assert_empty json_data
    assert_equal 0, response.parsed_body.dig("meta", "total")

    post records_path(project, "notes"), params: { data: { title: "Hello", status: "closed" } }, headers: headers, as: :json
    assert_response :conflict
  end

  test "a junction row in the trash leaves the many-to-many ids of the record" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      doctors, patients, junction = publish_doctors_patients(project)
      junction.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
      publish_model(junction.reload)
      doctor = Organizations::Model::Entry.for(doctors).create!
      first, second = 2.times.map { Organizations::Model::Entry.for(patients).create! }
      this_col, other_col = Organizations::Model::Entry.for(doctors).junction_columns(Organizations::Model::Entry.for(doctors).link_rules.first)
      rows = [ first, second ].map { |patient| Organizations::Model::Entry.for(junction.reload).create!(this_col => doctor.id, other_col => patient.id) }
      { doctor: doctor.id, second: second.id, row: rows.first.id, junction: junction.identifier }
    end
    headers = owner_headers

    delete records_path(project, ids[:junction], ids[:row]), headers: headers, as: :json
    assert_response :no_content

    get records_path(project, "doctors", ids[:doctor]), headers: headers, as: :json
    assert_equal [ ids[:second] ], json_data["patients_ids"]
    get records_path(project, "doctors"), headers: headers, as: :json
    assert_equal [ ids[:second] ], json_data.sole["patients_ids"]
  end

  test "rejects invalid types unique conflict pagination and unknown schema routes" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      flags = project.models.create!(name: "Flag", identifier: "flags")
      flags.model_attributes.create!(name: "On", identifier: "on", kind: "boolean")
      flags.model_attributes.create!(name: "Price", identifier: "price", kind: "decimal")
      publish_model(flags)
    end
    headers = owner_headers

    post records_path(project, "notes"), params: { data: { title: "Hello", status: "open" } }, headers: headers, as: :json
    post records_path(project, "notes"), params: { data: { title: "Hello", status: "closed" } }, headers: headers, as: :json
    assert_response :conflict
    assert_equal "conflict", json_error["code"]

    post records_path(project, "flags"), params: { data: { on: "false" } }, headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    post records_path(project, "flags"), params: { data: { on: true, price: 1.5 } }, headers: headers, as: :json
    assert_response :created
    assert_equal true, json_data["on"]
    assert_equal "1.5", json_data["price"]

    get "#{records_path(project, "notes")}?per_page=101", headers: headers, as: :json
    assert_response :unprocessable_content

    get "#{records_path(project, "notes")}?page=0", headers: headers, as: :json
    assert_response :unprocessable_content

    post records_path(project, "notes"), params: { data: [ { title: "Nope" } ] }, headers: headers, as: :json
    assert_response :unprocessable_content

    get "#{records_path(project, "notes")}?owned_by_id=1", headers: headers, as: :json
    assert_response :success

    get "#{records_path(project, "notes")}?page=2", headers: headers, as: :json
    assert_response :success
    assert_equal [], json_data
    assert_equal 2, response.parsed_body.dig("meta", "page")
    assert_equal 1, response.parsed_body.dig("meta", "total")

    get "/api/projects/#{project.identifier}/models", headers: headers, as: :json
    assert_response :not_found

    post records_path(project, "notes"), params: { data: { title: "Form", status: "open" } }, headers: headers
    assert_response :unsupported_media_type
  end

  test "recuts own rows ignores owned_by_id and forbids owned_by_id filters without all" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(model)
      grant_api!(member, %w[ read ])
      klass = Organizations::Model::Entry.for(model)
      hidden = klass.create!(title: "Secret", status: "open", owned_by_id: owner.id)
      { hidden: hidden.id, member: member.email, owner: owner.id }
    end
    headers = bearer_header(issue_token(ids[:member]))

    get records_path(project, "notes", ids[:hidden]), headers: headers, as: :json
    assert_response :not_found

    post records_path(project, "notes"),
         params: { data: { title: "Mine", status: "open", owned_by_id: ids[:owner] } },
         headers: headers, as: :json
    assert_response :created
    created_id = json_data["id"]
    member_id = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: ids[:member]).id }
    assert_equal member_id, json_data["owned_by_id"]
    assert_not_equal ids[:owner], json_data["owned_by_id"]

    get "#{records_path(project, "notes")}?owned_by_id=#{ids[:owner]}", headers: headers, as: :json
    assert_response :forbidden

    patch records_path(project, "notes", created_id),
          params: { data: { owned_by_id: ids[:owner] } },
          headers: headers, as: :json
    assert_response :success
    assert_equal member_id, json_data["owned_by_id"]
  end

  test "an omitted key takes the default, null stays null, required still refuses null and patch never applies it" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Chore", identifier: "chores")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true)
      model.model_attributes.create!(name: "Points", identifier: "points", kind: "integer", default_value: "5")
      model.model_attributes.create!(name: "Stage", identifier: "stage", kind: "enumeration", enum_values: %w[ todo done ], default_value: "todo")
      model.model_attributes.create!(name: "Level", identifier: "level", kind: "integer", required: true, default_value: "1")
      publish_model(model)
    end
    headers = owner_headers

    post records_path(project, "chores"), params: { data: { title: "A" } }, headers: headers, as: :json
    assert_response :created
    assert_equal [ 5, "todo", 1 ], json_data.values_at("points", "stage", "level")
    id = json_data["id"]

    post records_path(project, "chores"), params: { data: { title: "B", points: nil, stage: nil } }, headers: headers, as: :json
    assert_response :created
    assert_nil json_data["points"]
    assert_nil json_data["stage"]

    post records_path(project, "chores"), params: { data: { title: "C", level: nil } }, headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    patch records_path(project, "chores", id), params: { data: { points: nil } }, headers: headers, as: :json
    assert_response :success
    assert_nil json_data["points"]
    assert_equal "todo", json_data["stage"]
    patch records_path(project, "chores", id), params: { data: { title: "A2" } }, headers: headers, as: :json
    assert_nil json_data["points"]
  end

  test "conflicts on a repeated composite key and lets empty members through" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Invoice", identifier: "invoices")
      company = model.model_attributes.create!(name: "Company", identifier: "company", kind: "text")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
      model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      publish_model(model)
    end
    headers = owner_headers

    post records_path(project, "invoices"), params: { data: { company: "Acme", code: "A" } }, headers: headers, as: :json
    assert_response :created
    post records_path(project, "invoices"), params: { data: { company: "Acme", code: "A" } }, headers: headers, as: :json
    assert_response :conflict
    assert_equal "conflict", json_error["code"]
    assert_equal [ "A record with the same Company and Code already exists." ], json_error.dig("fields", "base")

    2.times do
      post records_path(project, "invoices"), params: { data: { company: "Acme" } }, headers: headers, as: :json
      assert_response :created
    end

    post records_path(project, "invoices"), params: { data: { company: "Acme", code: "B" } }, headers: headers, as: :json
    assert_response :created
    patch records_path(project, "invoices", json_data["id"]), params: { data: { code: "A" } }, headers: headers, as: :json
    assert_response :conflict
  end

  test "a relaxed required field is still required in the API until the publication" do
    project = seeded_project
    ticket = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Ticket", identifier: "tickets")
      model.model_attributes.create!(name: "Subject", identifier: "subject", kind: "text", required: true)
      model.model_attributes.create!(name: "Body", identifier: "body", kind: "text")
      publish_model(model)
    end
    headers = owner_headers

    Tenancy::Record.with_tenant("acme") { ticket.model_attributes.find_by!(identifier: "subject").update!(required: false) }

    post records_path(project, "tickets"), params: { data: { body: "no subject" } }, headers: headers, as: :json
    assert_response :unprocessable_content
    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    subject = json_data["models"].find { |model| model["identifier"] == "tickets" }["attributes"].find { |attribute| attribute["identifier"] == "subject" }
    assert_equal true, subject["required"]

    Tenancy::Record.with_tenant("acme") { publish_model(ticket.reload) }

    post records_path(project, "tickets"), params: { data: { body: "no subject" } }, headers: headers, as: :json
    assert_response :created
    assert_nil json_data["subject"]
    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    subject = json_data["models"].find { |model| model["identifier"] == "tickets" }["attributes"].find { |attribute| attribute["identifier"] == "subject" }
    assert_equal false, subject["required"]
  end

  test "an attribute made required after publishing fills the old rows and answers 422 once published" do
    project = seeded_project
    gadget = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Gadget", identifier: "gadgets")
      model.model_attributes.create!(name: "Label", identifier: "label", kind: "text")
      publish_model(model)
    end
    headers = owner_headers

    post records_path(project, "gadgets"), params: { data: { label: nil } }, headers: headers, as: :json
    assert_response :created
    old_id = json_data["id"]

    Tenancy::Record.with_tenant("acme") do
      gadget.model_attributes.find_by!(identifier: "label").update!(required: true, backfill_value: "unnamed")
    end
    post records_path(project, "gadgets"), params: { data: { label: nil } }, headers: headers, as: :json
    assert_response :created, "optional until Publish"

    Tenancy::Record.with_tenant("acme") { publish_model(gadget.reload) }

    get records_path(project, "gadgets", old_id), headers: headers, as: :json
    assert_equal "unnamed", json_data["label"]
    post records_path(project, "gadgets"), params: { data: { label: nil } }, headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]
    assert json_error["fields"].key?("label")
    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    label = json_data["models"].find { |model| model["identifier"] == "gadgets" }["attributes"].find { |attribute| attribute["identifier"] == "label" }
    assert_equal true, label["required"]
  end

  test "an attribute made unique after publishing conflicts with 409 and blanks stay NULL" do
    project = seeded_project
    badge = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(name: "Badge", identifier: "badges")
      model.model_attributes.create!(name: "Tag", identifier: "tag", kind: "text")
      publish_model(model)
    end
    headers = owner_headers

    2.times do
      post records_path(project, "badges"), params: { data: { tag: nil } }, headers: headers, as: :json
      assert_response :created
    end

    Tenancy::Record.with_tenant("acme") do
      badge.model_attributes.find_by!(identifier: "tag").update!(unique: true)
      publish_model(badge.reload)
    end

    post records_path(project, "badges"), params: { data: { tag: "" } }, headers: headers, as: :json
    assert_response :created
    assert_nil json_data["tag"]
    post records_path(project, "badges"), params: { data: { tag: "X" } }, headers: headers, as: :json
    assert_response :created
    post records_path(project, "badges"), params: { data: { tag: "X" } }, headers: headers, as: :json
    assert_response :conflict
    assert_equal "conflict", json_error["code"]
  end

  test "accepts a visible relation rejects an invisible one and conflicts on restrict" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, orders = publish_customers_orders(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(orders, email: "clerk@example.com")
      own_reader(customers, user: member)
      grant_api!(member, %w[ read ])
      hidden = Organizations::Model::Entry.for(customers).create!(owned_by_id: owner.id)
      visible = Organizations::Model::Entry.for(customers).create!(owned_by_id: member.id)
      { hidden: hidden.id, visible: visible.id, member: member.email }
    end
    headers = bearer_header(issue_token(ids[:member]))

    post records_path(project, "orders"), params: { data: { customer: ids[:hidden] } }, headers: headers, as: :json
    assert_response :unprocessable_content

    post records_path(project, "orders"), params: { data: { customer: ids[:visible] } }, headers: headers, as: :json
    assert_response :created
    assert_equal ids[:visible], json_data["customer_id"]
    order_id = json_data["id"]

    get "#{records_path(project, "orders")}?customer_id=#{ids[:visible]}", headers: owner_headers, as: :json
    assert_response :success
    assert_equal [ order_id ], json_data.map { |row| row["id"] }

    delete records_path(project, "customers", ids[:visible]), headers: owner_headers, as: :json
    assert_response :conflict
  end

  test "patches a relation using the serialized id key" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, orders = publish_customers_orders(project)
      first = Organizations::Model::Entry.for(customers).create!
      second = Organizations::Model::Entry.for(customers).create!
      { first: first.id, second: second.id }
    end
    headers = owner_headers

    post records_path(project, "orders"), params: { data: { customer: ids[:first] } }, headers: headers, as: :json
    assert_response :created
    order_id = json_data["id"]

    patch records_path(project, "orders", order_id),
          params: { data: { customer_id: ids[:second] } },
          headers: headers, as: :json
    assert_response :success
    assert_equal ids[:second], json_data["customer_id"]
  end

  test "many-to-many ids and a foreign key through the API record the change at both ends" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      publish_customers_orders(project)
      doctors, patients, = publish_doctors_patients(project)
      customers = project.models.find_by!(identifier: "customers")
      {
        doctor: Organizations::Model::Entry.for(doctors).create!.id, patient: Organizations::Model::Entry.for(patients).create!.id,
        customers: 2.times.map { Organizations::Model::Entry.for(customers).create!.id }
      }
    end
    headers = owner_headers

    patch records_path(project, "doctors", ids[:doctor]), params: { data: { patients_ids: [ ids[:patient] ] } }, headers:, as: :json
    assert_response :success
    patch records_path(project, "doctors", ids[:doctor]), params: { data: { patients_ids: [] } }, headers:, as: :json
    assert_response :success
    post records_path(project, "orders"), params: { data: { customer_id: ids[:customers].first } }, headers:, as: :json
    order = json_data["id"]
    patch records_path(project, "orders", order), params: { data: { customer_id: ids[:customers].last } }, headers:, as: :json
    assert_response :success

    events = Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.where(category: "record").order(:id).to_a }
    assert_equal [
      [ ids[:doctor], [ [ ids[:patient], "added" ] ] ], [ ids[:patient], [ [ ids[:doctor], "added" ] ] ],
      [ ids[:doctor], [ [ ids[:patient], "removed" ] ] ], [ ids[:patient], [ [ ids[:doctor], "removed" ] ] ],
      [ order, [ [ ids[:customers].first, "added" ] ] ], [ ids[:customers].first, [ [ order, "added" ] ] ],
      [ order, [ [ ids[:customers].first, "removed" ], [ ids[:customers].last, "added" ] ] ],
      [ ids[:customers].first, [ [ order, "removed" ] ] ], [ ids[:customers].last, [ [ order, "added" ] ] ]
    ], events.map { |event| [ event.auditable_id, event.diff["links"].map { |link| link.values_at("target_id", "change") } ] }
    assert(events.all? { |event| event.source == "api" })
  end

  test "replaces many-to-many ids and rejects ids when the junction has extras" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      doctors, patients, junction = publish_doctors_patients(project)
      doctor = Organizations::Model::Entry.for(doctors).create!
      first = Organizations::Model::Entry.for(patients).create!
      second = Organizations::Model::Entry.for(patients).create!
      { doctor: doctor.id, first: first.id, second: second.id, junction: junction.identifier }
    end
    headers = owner_headers

    patch records_path(project, "doctors", ids[:doctor]),
          params: { data: { patients_ids: [ ids[:first], ids[:second] ] } },
          headers: headers, as: :json
    assert_response :success
    assert_equal [ ids[:first], ids[:second] ].sort, json_data["patients_ids"].sort

    Tenancy::Record.with_tenant("acme") do
      junction = seeded_project.models.find_by!(identifier: ids[:junction])
      junction.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
      publish_model(junction.reload)
    end

    patch records_path(project, "doctors", ids[:doctor]),
          params: { data: { patients_ids: [ ids[:first] ] } },
          headers: headers, as: :json
    assert_response :unprocessable_content
  end

  test "attaches a json file and rejects mime and decoded size" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_assets(project) }
    headers = owner_headers
    png = Base64.strict_encode64(mini_png)

    post records_path(project, "assets"),
         params: { data: { photo: { filename: "photo.png", content_type: "image/png", data: png } } },
         headers: headers, as: :json
    assert_response :created
    assert_equal "photo.png", json_data.dig("photo", "filename")
    assert_equal "image/png", json_data.dig("photo", "content_type")
    assert json_data.dig("photo", "url").present?
    assert_match(/acme\.conectar\.localhost/, json_data.dig("photo", "url"))

    post records_path(project, "assets"),
         params: { data: { photo: "not-an-object" } },
         headers: headers, as: :json
    assert_response :unprocessable_content

    post records_path(project, "assets"),
         params: { data: { photo: { filename: "note.txt", content_type: "text/plain", data: Base64.strict_encode64("hello") } } },
         headers: headers, as: :json
    assert_response :unprocessable_content

    huge = Base64.strict_encode64("x" * (5.megabytes + 1))
    post records_path(project, "assets"),
         params: { data: { photo: { filename: "huge.png", content_type: "image/png", data: huge } } },
         headers: headers, as: :json
    assert_response :unprocessable_content
  end

  test "authorizes the file url like the record read" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_assets(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(model)
      grant_api!(member, %w[ read ])
      stranger = Organizations::User.create!(
        first_name: "No", last_name: "Access", email: "stranger@example.com", password: "password"
      )
      grant_api!(stranger, %w[ read ])
      klass = Organizations::Model::Entry.for(model)
      record = klass.new(owned_by_id: owner.id)
      record.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      record.save!
      {
        id: record.id,
        url: rails_blob_url(record.photo, expires_in: Organizations::Model::Entry::FILE_URL_TTL, host: tenant_api_host),
        member: member.email,
        stranger: stranger.email
      }
    end

    get records_path(project, "assets", ids[:id]), headers: owner_headers, as: :json
    assert_response :success
    assert_equal %w[ byte_size content_type filename url ], json_data["photo"].keys.sort
    assert_equal "photo.png", json_data.dig("photo", "filename")
    assert_equal "image/png", json_data.dig("photo", "content_type")

    get ids[:url]
    assert_response :unauthorized

    get ids[:url], headers: bearer_header(issue_token(ids[:stranger]))
    assert_response :forbidden

    get ids[:url], headers: bearer_header(issue_token(ids[:member]))
    assert_response :not_found

    get ids[:url], headers: owner_headers
    assert_response :redirect
    location = response.location
    get location
    assert_response :unauthorized

    get location, headers: owner_headers
    assert_response :success
    assert_equal "image/png", response.media_type
    assert response.body.start_with?("\x89PNG".b)
  end

  test "rejects a write without data and saves nothing" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    post records_path(project, "notes"), params: { data: { title: "Kept", status: "open" } }, headers: owner_headers, as: :json
    id = json_data["id"]

    post records_path(project, "notes"), params: { title: "Loose" }, headers: owner_headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    patch records_path(project, "notes", id), params: { data: "Later" }, headers: owner_headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    Tenancy::Record.with_tenant("acme") do
      assert_equal [ "Kept" ], Organizations::Model::Entry.for(project.models.find_by!(identifier: "notes")).pluck(:title)
    end
  end

  test "returns forbidden without the model permission and not found for drafts" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      project.models.create!(name: "Draft", identifier: "drafts")
      member = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      grant_api!(member, %w[ read ])
    end
    headers = bearer_header(issue_token("member@example.com"))

    get records_path(project, "notes"), headers: headers, as: :json
    assert_response :forbidden

    get records_path(project, "drafts"), headers: owner_headers, as: :json
    assert_response :not_found
  end

  test "serves a published model while its republish is running or failed" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      extra = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
      assert model.publish_later
      extra.update_columns(required: true)
    end
    headers = owner_headers

    get records_path(project, "notes"), headers: headers, as: :json
    assert_response :success

    Tenancy::Record.with_tenant("acme") do
      model = project.models.find_by!(identifier: "notes")
      model.apply_publication!
      assert model.reload.publication_error?
    end

    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    assert_includes response.parsed_body.dig("data", "models").map { |entry| entry["identifier"] }, "notes"
    post records_path(project, "notes"), params: { data: { title: "Still open" } }, headers: headers, as: :json
    assert_response :created
  end

  test "API writes record created, updated and discarded events with the token's user and source api" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    owner_id = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email).id }

    post records_path(project, "notes"), params: { data: { title: "Hello", status: "open" } }, headers: owner_headers, as: :json
    id = json_data["id"]
    patch records_path(project, "notes", id), params: { data: { amount: 2 } }, headers: basic_header(platform_users(:one).email, "password"), as: :json
    assert_response :success
    delete records_path(project, "notes", id), headers: owner_headers, as: :json
    assert_response :no_content

    events = Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.where(category: "record").order(:id).to_a }
    assert_equal %w[ record.created record.updated record.discarded ], events.map(&:action)
    events.each do |event|
      assert_equal [ "api", "Organizations::User", owner_id, id ], [ event.source, event.actor_type, event.actor_id, event.auditable_id ]
      assert_nil event.actor_label
    end
    assert_equal({ "changed" => %w[ title status ] }, events.first.diff)
    assert_equal({ "changed" => %w[ amount ] }, events.second.diff)
    assert_equal({ "state" => %w[ active discarded ] }, events.third.diff)
  end

  test "keeping values in history changes neither the discovery nor the records' JSON" do
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    headers = owner_headers
    post records_path(project, "notes"), params: { data: { title: "Hello", status: "open" } }, headers:, as: :json
    id = json_data["id"]
    read = -> { [ "/api/projects/#{project.identifier}", records_path(project, "notes"), records_path(project, "notes", id) ].map { |path| get(path, headers:, as: :json) && response.parsed_body } }

    before = read.call
    Tenancy::Record.with_tenant("acme") { model.model_attributes.each { |attribute| attribute.update!(history_values: true) } }
    assert_equal before, read.call
  end

  # Orçamento exato (test/test_helpers/query_budget_test_helper.rb): hoje não cresce com os registros.
  # O R1 (#207) tirou as consultas do `Entry.for` (26 → 18 no índice, 25 → 17 na ficha); a #208 lê as
  # permissões numa consulta só (18 → 15, 17 → 14).
  test "index query budget does not grow with the records" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_budget_models(project)
      seed_budget_doctors(project, 10)
    end
    headers = owner_headers

    assert_queries_count(15) { get records_path(project, "budget_doctors"), headers:, as: :json }
    assert_equal 10, json_data.length

    Tenancy::Record.with_tenant("acme") { seed_budget_doctors(project, 10) }
    assert_queries_count(15) { get records_path(project, "budget_doctors"), headers:, as: :json }
    assert_equal 20, json_data.length
  end

  test "show query budget" do
    project = seeded_project
    doctor_id = Tenancy::Record.with_tenant("acme") do
      publish_budget_models(project)
      seed_budget_doctors(project, 10).first
    end
    headers = owner_headers

    assert_queries_count(14) { get records_path(project, "budget_doctors", doctor_id), headers:, as: :json }
    assert_equal doctor_id, json_data["id"]
  end

  # Os modelos de junção carregam juntos (#208): cada regra N:N a mais custa só a leitura da sua junção.
  test "index query budget grows by one query per N:N rule" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_budget_models(project)
      publish_budget_surgeons(project)
      seed_budget_doctors(project, 5)
      seed_budget_doctors(project, 5, identifier: "budget_surgeons")
    end
    headers = owner_headers

    assert_queries_count(15) { get records_path(project, "budget_doctors"), headers:, as: :json }
    assert_queries_count(16) { get records_path(project, "budget_surgeons"), headers:, as: :json }
    assert_equal 5, json_data.length
    assert json_data.all? { |row| row["patients_ids"].length == 2 && row["clients_ids"].length == 2 }
  end

  test "the next request checks the permissions again" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    headers = owner_headers

    get records_path(project, "notes"), headers:, as: :json
    assert_response :success

    Tenancy::Record.with_tenant("acme") do
      Organizations::Permission.where(role: Organizations::Role.find_by!(identifier: "owner")).delete_all
    end

    get records_path(project, "notes"), headers:, as: :json
    assert_response :forbidden
  end

  test "q searches the text fields literally and a whole number also matches the id and integer fields" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      publish_tasks(project)
      klass = tasks_class(project)
      {
        percent: klass.create!(title: "Alpha 50%", amount: 4242).id,
        plain: klass.create!(title: "Alpha 500").id,
        underscore: klass.create!(title: "Gamma_x").id,
        other: klass.create!(title: "Gammax").id
      }
    end
    headers = owner_headers
    titles = ->(query) { get(tasks_path(project, query), headers:, as: :json) && json_data.map { |row| row["title"] } }

    assert_equal [ "Alpha 50%", "Alpha 500" ], titles.(q: "alpha")
    assert_equal [ "Alpha 50%" ], titles.(q: "50%")
    assert_equal [ "Gamma_x" ], titles.(q: "_")
    assert_equal [ "Alpha 50%" ], titles.(q: "4242")
    assert_equal [ "Gamma_x" ], titles.(q: ids[:underscore].to_s)
    assert_equal 4, titles.(q: "  ").size
    assert_equal 4, titles.(q: "").size
  end

  test "filter ORs the values of an attribute and ANDs the attributes, booleans by true or false" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_tasks(project)
      klass = tasks_class(project)
      klass.create!(title: "Open done", status: "open", done: true)
      klass.create!(title: "Open", status: "open", done: false)
      klass.create!(title: "Late done", status: "late", done: true)
      klass.create!(title: "Closed done", status: "closed", done: true)
    end
    headers = owner_headers
    titles = ->(query) { get(tasks_path(project, query), headers:, as: :json) && json_data.map { |row| row["title"] } }

    assert_equal [ "Open done", "Open", "Late done" ], titles.(filter: { status: %w[ open late ] })
    assert_equal [ "Open done", "Late done" ], titles.(filter: { status: %w[ open late ], done: [ "true" ] })
    assert_equal [ "Open" ], titles.(filter: { done: [ "false" ] })
    assert_equal [ "Closed done" ], titles.(filter: { status: "closed" })
    assert_response :success
  end

  test "sort orders by id, a scalar or a relation with ties by id in the same direction; id asc by default" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      publish_tasks(project)
      customers = Organizations::Model::Entry.for(project.models.find_by!(identifier: "customers"))
      first, second = customers.create!, customers.create!
      klass = tasks_class(project)
      [
        klass.create!(title: "B", amount: 2, customer_id: second.id),
        klass.create!(title: "A", amount: 1, customer_id: first.id),
        klass.create!(title: "C", amount: 2, customer_id: first.id)
      ].map(&:id)
    end
    headers = owner_headers
    order = ->(query) { get(tasks_path(project, query), headers:, as: :json) && json_data.map { |row| row["id"] } }
    b, a, c = ids

    assert_equal [ b, a, c ], order.({})
    assert_equal [ c, a, b ], order.(dir: "desc")
    assert_equal [ c, b, a ], order.(sort: "title", dir: "desc")
    assert_equal [ a, b, c ], order.(sort: "amount")
    assert_equal [ c, b, a ], order.(sort: "amount", dir: "desc")
    assert_equal [ a, c, b ], order.(sort: "customer_id", dir: "asc")
    assert_equal [ b, c, a ], order.(sort: "customer_id", dir: "desc")
    assert_equal [ c, a, b ], order.(sort: "id", dir: "desc")
  end

  test "the grid's copied API address answers its records in its order" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      klass = notes_class(project)
      [ [ "Beta", "open", 2 ], [ "Alpha", "open", 1 ], [ "Gamma", "closed", 3 ], [ "Delta", "open", 3 ] ].each do |title, status, amount|
        klass.create!(title:, status:, amount:)
      end
    end
    post tenant_login_url(host: tenant_api_host), params: { email: platform_users(:one).email, password: "password" }
    headers = owner_headers

    [ { q: "a", filter: { status: %w[ open ] }, sort: "amount", dir: "desc", page: "1" }, { filter: "open" }, { sort: "title" }, {} ].each do |query|
      get tenant_records_url(project, "notes", host: tenant_api_host), params: query
      assert_response :success
      grid = css_select("tbody tr[data-record-id]").map { |row| row["data-record-id"].to_i }
      address = css_select("header [data-clipboard-text-value]").first["data-clipboard-text-value"]

      get address, headers:, as: :json
      assert_response :success, "#{query} → #{address}"
      assert_equal grid, json_data.map { |row| row["id"] }, address
      assert_predicate grid, :any?
    end
  end

  test "meta.total counts the filtered set and pagination keeps its limits" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_tasks(project)
      klass = tasks_class(project)
      3.times { |index| klass.create!(title: "Open #{index}", status: "open") }
      klass.create!(title: "Closed", status: "closed")
    end
    headers = owner_headers

    get tasks_path(project, filter: { status: [ "open" ] }, per_page: 2, page: 2), headers:, as: :json
    assert_response :success
    assert_equal [ "Open 2" ], json_data.map { |row| row["title"] }
    assert_equal({ "page" => 2, "per_page" => 2, "total" => 3 }, response.parsed_body["meta"])

    get tasks_path(project, filter: { status: [ "closed" ] }, page: 2), headers:, as: :json
    assert_equal [ [], 1 ], [ json_data, response.parsed_body.dig("meta", "total") ]

    get tasks_path(project, q: "Open", per_page: 101), headers:, as: :json
    assert_response :unprocessable_content
    assert_nil json_error["fields"]
  end

  test "the query combines with owned_by_id and a relation id" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      publish_tasks(project, owned: true)
      owner = Organizations::User.order(:id).first
      other = Organizations::User.create!(first_name: "Oth", last_name: "Er", email: "other@example.com", password: "password", skip_default_group: true)
      customers = Organizations::Model::Entry.for(project.models.find_by!(identifier: "customers"))
      customer = customers.create!(owned_by_id: owner.id)
      klass = tasks_class(project)
      klass.create!(title: "Mine open", status: "open", customer_id: customer.id, owned_by_id: owner.id)
      klass.create!(title: "Mine open loose", status: "open", owned_by_id: owner.id)
      klass.create!(title: "Mine closed", status: "closed", customer_id: customer.id, owned_by_id: owner.id)
      klass.create!(title: "Other open", status: "open", customer_id: customer.id, owned_by_id: other.id)
      { owner: owner.id, customer: customer.id }
    end
    headers = owner_headers

    get tasks_path(project, filter: { status: [ "open" ] }, owned_by_id: ids[:owner], customer_id: ids[:customer]), headers:, as: :json
    assert_response :success
    assert_equal [ "Mine open" ], json_data.map { |row| row["title"] }
    assert_equal 1, response.parsed_body.dig("meta", "total")
  end

  test "the query never widens the own scope and never reaches the trash" do
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_tasks(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(model)
      grant_api!(member, %w[ read ])
      klass = tasks_class(project)
      klass.create!(title: "Theirs late", status: "late", owned_by_id: owner.id)
      klass.create!(title: "Mine open", status: "open", owned_by_id: member.id)
      klass.create!(title: "Mine binned", status: "open", owned_by_id: member.id).discard(actor: member)
      { member: member.email, owner: owner.id }
    end
    headers = bearer_header(issue_token(ids[:member]))

    get tasks_path(project, filter: { status: [ "late" ] }), headers:, as: :json
    assert_response :success
    assert_equal [ [], 0 ], [ json_data, response.parsed_body.dig("meta", "total") ]

    get tasks_path(project, q: "Theirs", sort: "title"), headers:, as: :json
    assert_equal [], json_data

    get tasks_path(project, q: "Mine", filter: { status: [ "open" ] }, sort: "title", dir: "desc"), headers:, as: :json
    assert_equal [ "Mine open" ], json_data.map { |row| row["title"] }

    get tasks_path(project, filter: { status: [ "late" ] }, owned_by_id: ids[:owner]), headers:, as: :json
    assert_response :forbidden
  end

  test "an invalid query parameter answers 422 with the refused parameter in fields and reads no record" do
    project = seeded_project
    table = Tenancy::Record.with_tenant("acme") do
      publish_tasks(project)
      tasks_class(project).create!(title: "Open", status: "open")
      tasks_class(project).table_name
    end
    headers = owner_headers
    {
      "filter[nope][]=x" => "filter[nope]",
      "filter[title][]=Open" => "filter[title]",
      "filter[due][]=2026-01-01" => "filter[due]",
      "filter[customer_id][]=1" => "filter[customer_id]",
      "filter[status][]=nope" => "filter[status]",
      "filter[status][]=open&filter[status][]=" => "filter[status]",
      "filter[status][x]=open" => "filter[status]",
      "filter=open" => "filter",
      "filter[]=open" => "filter",
      "sort=nope" => "sort",
      "sort=created_at" => "sort",
      "sort[]=id" => "sort",
      "dir=up" => "dir",
      "dir[]=asc" => "dir",
      "q[]=a" => "q",
      "q[a]=b" => "q"
    }.each do |query, parameter|
      assert_no_queries_match(/FROM "#{table}"/) { get "#{records_path(project, "tasks")}?#{query}", headers:, as: :json }
      assert_response :unprocessable_content, query
      error = json_error
      assert_equal [ 422, "validation" ], error.values_at("status", "code"), query
      assert_equal [ parameter ], error["fields"].keys, query
      assert_equal error["fields"][parameter].map { |text| "#{parameter} #{text}" }, error["messages"], query
    end

    get "#{records_path(project, "tasks")}?filter[status][]=nope&sort=nope&dir=up", headers: headers.merge("Accept-Language" => "pt-BR"), as: :json
    assert_equal %w[ sort dir filter[status] ], json_error["fields"].keys
    assert_equal [ "aceita só: open, closed, late" ], json_error["fields"]["filter[status]"]
    assert_includes json_error["messages"], "dir aceita só: asc, desc"

    get "#{records_path(project, "tasks")}?filter[title][]=Open&q[]=a", headers: headers.merge("Accept-Language" => "en"), as: :json
    assert_equal({ "q" => [ "takes a single value" ], "filter[title]" => [ "is not an attribute that filters" ] }, json_error["fields"])

    get "#{records_path(project, "tasks")}?filter=open", headers: headers.merge("Accept-Language" => "en"), as: :json
    assert_equal({ "filter" => [ "takes filter[attribute][]=value" ] }, json_error["fields"])
  end

  test "blank sort, dir and filter are no query" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_tasks(project)
      tasks_class(project).create!(title: "Only")
    end

    get "#{records_path(project, "tasks")}?q=&sort=&dir=&filter=", headers: owner_headers, as: :json
    assert_response :success
    assert_equal [ "Only" ], json_data.map { |row| row["title"] }
  end

  test "index query budget with a query does not grow with the records" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_tasks(project)
      seed_tasks(project, 10)
    end
    headers = owner_headers
    path = tasks_path(project, q: "Task", filter: { status: [ "open" ], done: [ "true" ] }, sort: "customer_id", dir: "desc")

    assert_queries_count(11) { get path, headers:, as: :json }
    assert_equal 10, json_data.length

    Tenancy::Record.with_tenant("acme") { seed_tasks(project, 10) }
    assert_queries_count(11) { get path, headers:, as: :json }
    assert_equal 20, json_data.length
  end

  private
  def tasks_class(project)
    Organizations::Model::Entry.for(project.models.find_by!(identifier: "tasks"))
  end

  def tasks_path(project, query = {})
    path = records_path(project, "tasks")
    query.empty? ? path : "#{path}?#{query.to_query}"
  end

  # Text, enumeration, boolean, integer, date and an N:1 relation: what filters, sorts and does neither.
  def publish_tasks(project, owned: false)
    customers = project.models.create!(name: "Customer", identifier: "customers", owned:)
    publish_model(customers)
    model = project.models.create!(name: "Task", identifier: "tasks", owned:)
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed late ])
    model.model_attributes.create!(name: "Done", identifier: "done", kind: "boolean")
    model.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
    model.model_attributes.create!(name: "Due", identifier: "due", kind: "date")
    model.model_attributes.create!(name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one", related_model: customers)
    publish_model(model)
  end

  def seed_tasks(project, count)
    customers = Organizations::Model::Entry.for(project.models.find_by!(identifier: "customers"))
    count.times { |index| tasks_class(project).create!(title: "Task #{index}", status: "open", done: true, customer_id: customers.create!.id) }
  end

  def owner_headers
    bearer_header(issue_token(platform_users(:one).email))
  end

  def notes_class(project)
    Organizations::Model::Entry.for(project.models.find_by!(identifier: "notes"))
  end

  def records_path(project, model, id = nil)
    path = "/api/projects/#{project.identifier}/#{model}"
    id ? "#{path}/#{id}" : path
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end

  def publish_notes(project, owned: false)
    model = project.models.create!(name: "Note", identifier: "notes", owned:)
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true, unique: true)
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
    model.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
    publish_model(model)
  end

  def publish_assets(project, owned: false)
    model = project.models.create!(name: "Asset", identifier: "assets", owned:)
    model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
    publish_model(model)
  end

  def publish_customers_orders(project, owned: false)
    customers = project.models.create!(name: "Customer", identifier: "customers", owned:)
    publish_model(customers)
    orders = project.models.create!(name: "Order", identifier: "orders", owned:)
    orders.model_attributes.create!(
      name: "Customer", identifier: "customer", kind: "relation",
      cardinality: "n_to_one", related_model: customers, required: true
    )
    publish_model(orders)
    [ customers.reload, orders.reload ]
  end

  def publish_doctors_patients(project)
    doctors = project.models.create!(name: "Doctor", identifier: "doctors")
    patients = project.models.create!(name: "Patient", identifier: "patients")
    publish_model(patients)
    relation = doctors.model_attributes.new(
      name: "Patients", identifier: "patients", kind: "relation",
      cardinality: "n_to_n", related_model: patients
    )
    assert relation.save_with_junction
    junction = Organizations::Model.find(relation.junction_model_id)
    publish_model(doctors)
    [ doctors.reload, patients.reload, junction.reload ]
  end

  def publish_model(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def own_reader(model, email: "member@example.com", user: nil)
    role = Organizations::Role.create!(name: "#{model.name} owner #{SecureRandom.hex(2)}")
    role.permissions.create!(
      project: model.project.identifier,
      resource: model.identifier,
      action: "manage",
      scope: "own"
    )
    group = Organizations::Group.create!(name: "#{model.name} owners #{SecureRandom.hex(2)}")
    group.group_roles.create!(role:)
    user ||= Organizations::User.create!(
      first_name: "Mem", last_name: "Ber", email:, password: "password",
      skip_default_group: true
    )
    user.memberships.create!(group:) unless user.memberships.exists?(group_id: group.id)
    user
  end

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end
end
