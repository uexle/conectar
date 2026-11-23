require "test_helper"

class Api::ProjectsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_api_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "lists creates shows published models patches and keeps ficha off records" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      project.models.create!(name: "Draft", identifier: "drafts")
      notes = project.models.find_by!(identifier: "notes")
      notes.model_attributes.create!(name: "Body", identifier: "body", kind: "text")
    end
    headers = owner_headers

    get "/api/projects", headers: headers, as: :json
    assert_response :success
    row = json_data.find { |item| item["identifier"] == project.identifier }
    assert_equal "Acme", row["name"]
    refute row.key?("models")
    refute row.key?("id")
    assert_equal 1, response.parsed_body.dig("meta", "total")
    assert_equal 25, response.parsed_body.dig("meta", "per_page")

    post "/api/projects", params: { data: {} }, headers: headers, as: :json
    assert_response :unprocessable_content
    assert_equal "validation", json_error["code"]

    post "/api/projects",
         params: { data: { name: "Shop", identifier: "customident12" } },
         headers: headers, as: :json
    assert_response :created
    assert_equal "Shop", json_data["name"]
    assert_match(/\A[a-z0-9]{12}\z/, json_data["identifier"])
    refute_equal "customident12", json_data["identifier"]
    assert_equal [], json_data["models"]
    created_id = json_data["identifier"]

    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    assert_response :success
    notes = json_data["models"].find { |model| model["identifier"] == "notes" }
    assert notes
    assert_equal "Note", notes["name"]
    assert_equal false, notes["owned"]
    assert_equal false, notes["junction"]
    assert_equal %w[ title status amount ], notes["attributes"].map { |attribute| attribute["identifier"] }
    title = notes["attributes"].find { |attribute| attribute["identifier"] == "title" }
    assert_equal "text", title["kind"]
    assert_equal true, title["required"]
    assert_equal true, title["unique"]
    assert_nil title["cardinality"]
    assert_nil title["related_identifier"]
    assert_nil title["junction_identifier"]
    assert_nil title["enum_values"]
    status = notes["attributes"].find { |attribute| attribute["identifier"] == "status" }
    assert_equal %w[ open closed ], status["enum_values"]
    refute json_data["models"].any? { |model| model["identifier"] == "drafts" }

    get "/api/projects/zzzzzzzzzzzz", headers: headers, as: :json
    assert_response :not_found

    get "/api/projects/#{project.identifier}/notes", headers: headers, as: :json
    assert_response :success
    assert json_data.is_a?(Array)

    patch "/api/projects/#{created_id}",
          params: { data: { name: "Store", identifier: "ignoredident1" } },
          headers: headers, as: :json
    assert_response :success
    assert_equal "Store", json_data["name"]
    assert_equal created_id, json_data["identifier"]

    delete "/api/projects/#{created_id}", headers: headers, as: :json
    assert_response :no_content
  end

  test "forbids members without projects and refuses last project and plan limit" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      member = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      grant_api!(member, %w[ read ])
      project.grant_manage_to(member)
      clerk = Organizations::User.create!(first_name: "Clerk", last_name: "User", email: "clerk@example.com", password: "password")
      grant_api!(clerk, %w[ read ])
      grant_projects!(clerk, %w[ read create ])
    end
    member_headers = bearer_header(issue_token("member@example.com"))
    clerk_headers = bearer_header(issue_token("clerk@example.com"))
    headers = owner_headers

    get "/api/projects", headers: member_headers, as: :json
    assert_response :forbidden

    get "/api/projects/#{project.identifier}", headers: member_headers, as: :json
    assert_response :forbidden

    get "/api/account", headers: member_headers, as: :json
    assert_response :success

    post "/api/projects", params: { data: { name: "Clerk shop" } }, headers: clerk_headers, as: :json
    assert_response :created
    clerk_project = json_data["identifier"]
    Tenancy::Record.with_tenant("acme") do
      clerk = Organizations::User.find_by!(email: "clerk@example.com")
      assert clerk.allow?(:schema, :manage, project: clerk_project)
      assert_not clerk.allow?(:users, :read)
    end

    delete "/api/projects/#{project.identifier}", headers: headers, as: :json
    assert_response :no_content

    delete "/api/projects/#{clerk_project}", headers: headers, as: :json
    assert_response :unprocessable_content

    singleton = Organizations::Project.singleton_class
    singleton.alias_method :count_without_limit, :count
    singleton.define_method(:count) { Organizations::Project::PLAN_LIMIT }
    post "/api/projects", params: { data: { name: "Overflow" } }, headers: headers, as: :json
    assert_response :unprocessable_content
  ensure
    singleton = Organizations::Project.singleton_class
    if singleton.method_defined?(:count_without_limit)
      singleton.alias_method :count, :count_without_limit
      singleton.remove_method :count_without_limit
    end
  end

  test "does not apply the project plan limit on the standard plan" do
    Platform::Organization.find_by!(slug: "acme").update!(plan: "standard")
    singleton = Organizations::Project.singleton_class
    singleton.alias_method :count_without_limit, :count
    singleton.define_method(:count) { Organizations::Project::PLAN_LIMIT }
    post "/api/projects", params: { data: { name: "Overflow" } }, headers: owner_headers, as: :json
    assert_response :created
  ensure
    singleton = Organizations::Project.singleton_class
    if singleton.method_defined?(:count_without_limit)
      singleton.alias_method :count, :count_without_limit
      singleton.remove_method :count_without_limit
    end
  end

  test "includes published relations and junctions without unpublished attributes" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_doctors_patients(project) }
    headers = owner_headers

    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    assert_response :success
    doctors = json_data["models"].find { |model| model["identifier"] == "doctors" }
    patients_rel = doctors["attributes"].find { |attribute| attribute["identifier"] == "patients" }
    assert_equal "relation", patients_rel["kind"]
    assert_equal "n_to_n", patients_rel["cardinality"]
    assert_equal "patients", patients_rel["related_identifier"]
    assert_match(/\A[a-z][a-z0-9_]{1,63}\z/, patients_rel["junction_identifier"])
    junction = json_data["models"].find { |model| model["junction"] }
    assert junction
    assert_equal patients_rel["junction_identifier"], junction["identifier"]
  end

  test "exposes applied composite unique keys in key and member order" do
    project = seeded_project
    attributes = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      publish_invoices(project)
    end
    headers = owner_headers

    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    assert_response :success
    assert_equal [ { "attributes" => %w[ company code ] } ], discovered_keys("invoices")
    assert_equal [], discovered_keys("notes")

    Tenancy::Record.with_tenant("acme") do
      invoices(project).unique_keys.create!(attribute_ids: [ attributes[:region].id, attributes[:company].id ])
    end
    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    assert_equal [ %w[ company code ] ], discovered_keys("invoices").pluck("attributes")

    Tenancy::Record.with_tenant("acme") { publish_model(invoices(project)) }
    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    assert_equal [ %w[ company code ], %w[ region company ] ], discovered_keys("invoices").pluck("attributes")

    Tenancy::Record.with_tenant("acme") do
      assert invoices(project).unique_keys.first.remove
    end
    patch "/api/projects/#{project.identifier}", params: { data: { name: "Acme" } }, headers: headers, as: :json
    assert_response :success
    assert_equal [ %w[ company code ], %w[ region company ] ], discovered_keys("invoices").pluck("attributes")

    Tenancy::Record.with_tenant("acme") { publish_model(invoices(project)) }
    get "/api/projects/#{project.identifier}", headers: headers, as: :json
    assert_equal [ %w[ region company ] ], discovered_keys("invoices").pluck("attributes")
  end

  test "discovery queries do not grow with models and unique keys" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_invoices(project) }
    headers = owner_headers
    get "/api/projects/#{project.identifier}", headers: headers, as: :json

    one = count_queries { get "/api/projects/#{project.identifier}", headers: headers, as: :json }
    Tenancy::Record.with_tenant("acme") { publish_invoices(project, identifier: "receipts") }
    two = count_queries { get "/api/projects/#{project.identifier}", headers: headers, as: :json }

    assert_equal [ 1, 2 ], json_data["models"].map { |model| model["unique_keys"].size }
    assert_equal one, two
  end

  private
  def owner_headers
    bearer_header(issue_token(platform_users(:one).email))
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end

  def grant_projects!(user, actions, scope: "all")
    suffix = SecureRandom.hex(4)
    role = Organizations::Role.create!(name: "Projects #{actions.join}-#{suffix}")
    actions.each do |action|
      role.permissions.create!(project: "*", resource: "projects", action: action, scope: scope)
    end
    group = Organizations::Group.create!(name: "Projects #{actions.join}-#{suffix}")
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
  end

  def publish_notes(project)
    model = project.models.create!(name: "Note", identifier: "notes")
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true, unique: true)
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
    model.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
    publish_model(model)
  end

  def publish_doctors_patients(project)
    doctors = project.models.create!(name: "Doctor", identifier: "doctors")
    patients = project.models.create!(name: "Patient", identifier: "patients")
    publish_model(patients)
    assert doctors.model_attributes.new(
      name: "Patients", identifier: "patients", kind: "relation",
      cardinality: "n_to_n", related_model: patients
    ).save_with_junction
    publish_model(doctors)
  end

  def publish_invoices(project, identifier: "invoices")
    model = project.models.create!(name: identifier.capitalize, identifier:)
    company = model.model_attributes.create!(name: "Company", identifier: "company", kind: "text")
    code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
    region = model.model_attributes.create!(name: "Region", identifier: "region", kind: "text")
    model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
    model.unique_keys.create!(attribute_ids: [ region.id, company.id ]) if identifier != "invoices"
    publish_model(model)
    { company:, code:, region: }
  end

  def invoices(project)
    Organizations::Model.find_by!(project_id: project.id, identifier: "invoices")
  end

  def discovered_keys(identifier)
    json_data["models"].find { |model| model["identifier"] == identifier }.fetch("unique_keys")
  end

  def count_queries(&block)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:cached] || payload[:name].in?(%w[ SCHEMA TRANSACTION ]) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end

  def publish_model(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
  end
end
