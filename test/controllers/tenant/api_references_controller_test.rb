require "test_helper"

class Tenant::ApiReferencesControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "requires authentication" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }

    get ref_url(project, "notes")

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "opens the first operation over the real origin, identifiers and table, and is not stored" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) && publish_customers(project) }
    sign_in_tenant

    get ref_url(project, "notes")

    assert_response :success
    assert_includes response.headers["Cache-Control"], "no-store"
    assert_select "title", "List Note · Note · API · conectar"
    assert_select "h1", count: 1, text: "List Note"
    assert_includes response.body, "http://#{tenant_host}/api/projects/#{project.identifier}/notes?filter[status][]=open&amp;page=1"
    assert_equal %w[ page per_page q filter[status][] sort dir ], css_select("#fields button[data-key]").first(6).map { |key| key["data-key"] }
    %w[exemplo. /loja/ pedidos PED-1042 nf-1042].each { |fictional| assert_not_includes response.body, fictional }
    assert_select "nav[aria-label=Breadcrumb] a[href=?]", tenant_project_path(project), text: project.name
    assert_select "nav[aria-label=Breadcrumb] a[href=?]", tenant_records_path(project, "notes"), text: "Note"
    assert_select "nav[aria-label=Breadcrumb] [aria-current=page]", text: "API"
    assert_select "a[href=?][data-command='Back to records'][data-command-keywords=api]", tenant_records_path(project, "notes"), text: "Records" do
      assert_select "svg[aria-hidden=true]", count: 1
    end
    assert_select "a[href=?][data-command='API reference']", tenant_api_reference_path(project, "notes"), count: 0
    assert_select "[role=tablist][aria-label=Authentication] [role=tab]", count: 2
    assert_select "[data-field-key=title]"
    assert_select "#api-notice", count: 0
  end

  test "navigation: Começo, this table's operations and the other tables of the description" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) && publish_customers(project) && project.models.create!(name: "Draft", identifier: "drafts") }
    sign_in_tenant

    get ref_url(project, "notes", section: "records-create")

    assert_response :success
    assert_select "h1", text: "Create a record in Note"
    assert_select "nav a[aria-current=page][href=?]", tenant_api_reference_path(project, "notes", section: "records-create")
    %w[ list show create update delete ].each do |name|
      assert_select "nav a[href=?][data-command][data-command-keywords=api]:not([aria-keyshortcuts])", tenant_api_reference_path(project, "notes", section: "records-#{name}")
    end
    assert_select "nav a[href=?]", tenant_api_reference_path(project, "customers"), text: "Customer"
    assert_select "nav a[href=?]", tenant_api_reference_path(project, "drafts"), count: 0
    assert_select "nav", text: /Other tables/

    get ref_url(project, "customers")
    assert_equal %w[ page per_page q sort dir id created_at updated_at ], css_select("#fields button[data-key]").map { |key| key["data-key"] }
  end

  test "every section of the guide answers; another is 404 in the shell" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    sign_in_tenant

    Api::Guide::SECTIONS.each do |section|
      get ref_url(project, "notes", section:)
      assert_response :success, section
    end
    get ref_url(project, "notes", section: "list")
    assert_response :not_found
    assert_select "#main"
  end

  test "a reader sees only list and show; other records sections are 404 and leave the navigation" do
    project = seeded_project
    reader = Tenancy::Record.with_tenant("acme") { member_with(publish_notes(project), "read") }
    sign_in_tenant(reader.email)

    get ref_url(project, "notes", section: "records-show")
    assert_response :success
    assert_select "nav a[href=?]", tenant_api_reference_path(project, "notes", section: "records-create"), count: 0
    assert_select "nav a[href=?]", tenant_api_reference_path(project, "notes", section: "records-delete"), count: 0

    %w[records-create records-update records-delete].each do |section|
      get ref_url(project, "notes", section:)
      assert_response :not_found, section
    end
  end

  test "opens the first operation the person may call" do
    project = seeded_project
    creator = Tenancy::Record.with_tenant("acme") { member_with(publish_notes(project), "create") }
    sign_in_tenant(creator.email)

    get ref_url(project, "notes")

    assert_response :success
    assert_select "h1", text: "Create a record in Note"
  end

  test "missing or unpublished model is 404; a published one without an operation is 403" do
    project = seeded_project
    reader = Tenancy::Record.with_tenant("acme") do
      project.models.create!(name: "Draft", identifier: "drafts")
      publish_customers(project)
      member_with(publish_notes(project), "read")
    end
    sign_in_tenant(reader.email)

    get ref_url(project, "nothing")
    assert_response :not_found
    get ref_url(project, "drafts")
    assert_response :not_found
    get ref_url(project, "customers")
    assert_response :forbidden
  end

  test "a person with a model permission only in another project gets the project's 403 and none of its tables" do
    project = seeded_project
    stranger = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      other = Organizations::Project.create!(name: "Elsewhere")
      member_with(publish_model(other.models.create!(identifier: "notes", name: "Elsewhere notes")), "manage")
    end
    sign_in_tenant(stranger.email)

    get ref_url(project, "notes")

    assert_response :forbidden
    assert_not_includes response.body, "/api/projects/#{project.identifier}"
    assert_select "a[href^=?]", "/#{project.identifier}/notes/api", count: 0
  end

  test "without the api permission the page opens with the notice and the examples" do
    project = seeded_project
    reader = Tenancy::Record.with_tenant("acme") { member_with(publish_notes(project), "read") }
    sign_in_tenant(reader.email)

    get ref_url(project, "notes")

    assert_response :success
    assert_select "#api-notice", text: /does not use the API/
    assert_select "#request pre"
  end

  test "the authentication selector shows only the schemes the environment allows" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      assert Organizations::Setting[:access].update(jwt_enabled: true, basic_enabled: false)
    end
    sign_in_tenant

    get ref_url(project, "notes")

    assert_select "[role=tablist][aria-label=Authentication] [role=tab]", count: 1, text: "Bearer"
    assert_not_includes response.body, "-u &quot;$EMAIL:$PASSWORD&quot;"
  end

  test "the 409 and 422 name the table's own fields and nothing is written" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) && publish_assets(project) }
    sign_in_tenant
    counts = -> { Tenancy::Record.with_tenant("acme") { [ notes_class(project).count, ActiveStorage::Blob.count, ActiveStorage::Attachment.count ] } }
    before = counts.()

    get ref_url(project, "notes", section: "records-create")
    assert_includes response.body, "Title has already been taken"
    assert_not_includes response.body, "Código"
    get ref_url(project, "assets", section: "records-show")
    assert_response :success
    assert_includes response.body, "example.pdf"

    assert_equal before, counts.()
  end

  test "the API link: grid and Structure of a table in the description, the record's reference block" do
    project = seeded_project
    record = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      project.models.create!(name: "Draft", identifier: "drafts")
      notes_class(project).create!(title: "First")
    end
    notes, draft = Tenancy::Record.with_tenant("acme") { [ project.models.find_by!(identifier: "notes"), project.models.find_by!(identifier: "drafts") ] }
    sign_in_tenant
    link = ->(section = nil) { tenant_api_reference_path(project, "notes", section:) }

    get tenant_records_url(project, "notes", host: tenant_host)
    assert_select "a.border-ui-border[href=?][data-command='API reference']", link.(), text: "API" do
      assert_select "svg[aria-hidden=true]", count: 1
    end
    get tenant_model_url(project, notes, host: tenant_host)
    assert_select "a.border-ui-border[href=?][data-command='API reference']", link.(), text: "API"
    get tenant_model_url(project, draft, host: tenant_host)
    assert_select "a[href*='/api']", count: 0
    get tenant_record_url(project, "notes", record, host: tenant_host)
    assert_select "a[href=?][data-command='API reference']", link.("records-show")
  end

  test "no API link where the table is outside the person's description" do
    project = seeded_project
    schema_reader = Tenancy::Record.with_tenant("acme") do
      notes = publish_notes(project)
      member_with(notes, "read", resource: "schema")
    end
    notes = Tenancy::Record.with_tenant("acme") { project.models.find_by!(identifier: "notes") }
    sign_in_tenant(schema_reader.email)

    get tenant_model_url(project, notes, host: tenant_host)

    assert_response :success
    assert_select "a[href=?]", tenant_api_reference_path(project, "notes"), count: 0
  end

  private

  def tenant_host = "acme.conectar.localhost"

  def ref_url(project, model, section: nil) = tenant_api_reference_url(project, model, section:, host: tenant_host)

  def sign_in_tenant(email = platform_users(:one).email)
    post tenant_login_url(host: tenant_host), params: { email:, password: "password" }
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end

  def publish_notes(project)
    model = project.models.create!(name: "Note", identifier: "notes")
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true, unique: true)
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
    publish_model(model)
  end

  def publish_customers(project)
    publish_model(project.models.create!(name: "Customer", identifier: "customers"))
  end

  def publish_assets(project)
    model = project.models.create!(name: "Asset", identifier: "assets")
    model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
    publish_model(model)
  end

  def notes_class(project)
    Organizations::Model::Entry.for(project.models.find_by!(identifier: "notes"))
  end

  def publish_model(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  # A person whose only role allows `action` on the model (or on `resource:`) in one project.
  def member_with(model, action, resource: model.identifier)
    role = Organizations::Role.create!(name: "#{resource} #{action} #{SecureRandom.hex(2)}")
    role.permissions.create!(project: model.project.identifier, resource:, action:, scope: "all")
    group = Organizations::Group.create!(name: "#{resource} #{action} #{SecureRandom.hex(2)}")
    group.group_roles.create!(role:)
    user = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "#{action}-#{SecureRandom.hex(3)}@example.com",
                                       password: "password", skip_default_group: true)
    user.memberships.create!(group:)
    user
  end
end
