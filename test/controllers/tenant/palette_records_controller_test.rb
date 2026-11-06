require "test_helper"

class Tenant::PaletteRecordsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "requires authentication" do
    get palette_url(project: seeded_project.identifier, q: "alpha")

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "finds records across the readable tables of the project" do
    sign_in_tenant
    project = seeded_project
    note, task = Tenancy::Record.with_tenant("acme") do
      [ publish(project, "Note", "notes", "title").create!(title: "Alpha note"), publish(project, "Task", "tasks", "name").create!(name: "Alpha task") ]
    end

    get palette_url(project: project.identifier, q: "alph")

    assert_response :success
    assert_select "a[role=option][href=?]", tenant_record_path(project, "notes", note.id), text: /\AAlpha note\s+Note\z/
    assert_select "a[role=option][href=?]", tenant_record_path(project, "tasks", task.id), text: /\AAlpha task\s+Task\z/
    assert_select "a[id^=palette-record-][role=option]", count: 2
    assert_no_match(/<html/, response.body)
  end

  test "leaves out records in the trash" do
    sign_in_tenant
    project = seeded_project
    kept = Tenancy::Record.with_tenant("acme") do
      klass = publish(project, "Note", "notes", "title")
      assert klass.create!(title: "Alpha gone").discard
      klass.create!(title: "Alpha kept")
    end

    get palette_url(project: project.identifier, q: "alph")

    assert_select "a[role=option]", count: 1
    assert_select "a[role=option][href=?]", tenant_record_path(project, "notes", kept.id), text: /Alpha kept/
  end

  test "labels a record by its display field and still searches the text fields" do
    sign_in_tenant
    project = seeded_project
    order = Tenancy::Record.with_tenant("acme") do
      publish(project, "Order", "orders", "title")
      model = Organizations::Model.find_by!(identifier: "orders")
      code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "integer")
      assert model.publish_later
      model.apply_publication!
      model.reload.update!(display_attribute_id: code.id)
      Organizations::Model::Entry.for(model.reload).create!(title: "Alpha order", code: 4321)
    end

    get palette_url(project: project.identifier, q: "alpha")

    assert_select "a[role=option][href=?]", tenant_record_path(project, "orders", order.id), text: /\A4,321\s+Order\z/
  end

  test "a short query finds nothing" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish(project, "Note", "notes", "title").create!(title: "Alpha") }

    get palette_url(project: project.identifier, q: "a")
    assert_response :success
    assert_select "a[role=option]", 0
  end

  test "keeps to five records per table and twelve in all" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      %w[ notes tasks ideas ].each do |identifier|
        klass = publish(project, identifier.capitalize.singularize, identifier, "title")
        7.times { |index| klass.create!(title: "Match #{index}") }
      end
    end

    get palette_url(project: project.identifier, q: "match")

    assert_select "a[role=option]", 12
    assert_select "a[role=option][href*='/ideas/']", 5
    assert_select "a[role=option][href*='/notes/']", 5
    assert_select "a[role=option][href*='/tasks/']", 2
  end

  test "reads like and quotes as text" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      klass = publish(project, "Note", "notes", "title")
      klass.create!(title: "50% off")
      klass.create!(title: "500 off")
      klass.create!(title: "it's_ok")
      klass.create!(title: "itsXok")
    end

    get palette_url(project: project.identifier, q: "50%")
    assert_select "a[role=option]", 1

    get palette_url(project: project.identifier, q: "it's_")
    assert_select "a[role=option]", 1
  end

  test "a member only sees the tables and rows the permission reaches" do
    project = seeded_project
    mine, = Tenancy::Record.with_tenant("acme") do
      notes = publish(project, "Note", "notes", "title", owned: true)
      publish(project, "Task", "tasks", "name").create!(name: "Alpha secret")
      member = reader("notes")
      [ notes.create!(title: "Alpha mine", owned_by_id: member.id), notes.create!(title: "Alpha theirs", owned_by_id: Organizations::User.order(:id).first.id) ]
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get palette_url(project: project.identifier, q: "alpha")

    assert_response :success
    assert_select "a[role=option]", 1
    assert_select "a[role=option][href=?]", tenant_record_path(project, "notes", mine.id)
  end

  test "refuses a project the person cannot reach and a project that does not exist" do
    project = seeded_project
    other = Tenancy::Record.with_tenant("acme") do
      other = Organizations::Project.create!(name: "Other")
      publish(other, "Note", "notes", "title")
      reader("notes", project_identifier: other.identifier)
      other
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get palette_url(project: project.identifier, q: "alpha")
    assert_response :forbidden

    get palette_url(project: other.identifier, q: "alpha")
    assert_response :success

    get palette_url(project: "zzzzzzzzzzzz", q: "alpha")
    assert_response :not_found
  end

  test "asks one query per readable table" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish(project, "Note", "notes", "title").create!(title: "Alpha")
      publish(project, "Task", "tasks", "name").create!(name: "Alpha")
    end
    get palette_url(project: project.identifier, q: "alpha")

    queries = 0
    counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      get palette_url(project: project.identifier, q: "alpha")
    end
    two_tables = queries

    Tenancy::Record.with_tenant("acme") { publish(project, "Idea", "ideas", "title").create!(title: "Alpha") }
    get palette_url(project: project.identifier, q: "alpha")
    queries = 0
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      get palette_url(project: project.identifier, q: "alpha")
    end

    assert_operator queries - two_tables, :<=, 3, "each table adds its own query, and little else"
  end

  private

  def tenant_host = "acme.conectar.localhost"

  def palette_url(**params) = tenant_palette_records_url(host: tenant_host, **params)

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end

  def publish(project, name, identifier, field, owned: false)
    model = project.models.create!(name:, identifier:, owned:)
    model.model_attributes.create!(name: field.capitalize, identifier: field, kind: "text")
    assert model.publish_later
    model.apply_publication!
    Organizations::Model::Entry.for(model.reload)
  end

  def reader(identifier, project_identifier: nil)
    role = Organizations::Role.create!(name: "Reader")
    role.permissions.create!(project: project_identifier || seeded_project.identifier, resource: identifier, action: "read", scope: "own")
    group = Organizations::Group.create!(name: "Readers")
    group.group_roles.create!(role:)
    user = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password", skip_default_group: true)
    user.memberships.create!(group:)
    user
  end
end
