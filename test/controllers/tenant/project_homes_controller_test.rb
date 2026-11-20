require "test_helper"

class Tenant::ProjectHomesControllerTest < ActionDispatch::IntegrationTest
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
    get tenant_project_url(seeded_project)

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "shows the project's panel and remembers the context" do
    sign_in
    project = seeded_project

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "title", text: "Acme · conectar"
    assert_select "main header p", text: "Project #{project.identifier}"
    assert_select "main h1", text: "Acme"
    assert_select "main header p", text: "The tables of this project, what is in draft and what changed."
    assert_select "main header button[data-action='command-palette#open']"
    assert_select "aside#app-shell-sidebar a[aria-current=page]", count: 0
    assert_select "aside button[aria-haspopup=menu]", text: /Acme/
    assert_select "aside [role=menu][aria-label=Project] a[aria-current=true]", text: "Acme"
    assert cookies[:project_identifier]
    assert_no_match(/domain=/i, headers["Set-Cookie"].to_s)
  end

  test "the builder sees attention, publication, tables with drafts and failures, the API and the activity" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      write(notes, { "title" => "First" })
      write(notes, { "title" => "Second" })
      project.models.create!(name: "Returns", identifier: "returns").model_attributes.create!(name: "Reason", identifier: "reason", kind: "text")
      project.models.create!(name: "Suppliers", identifier: "suppliers").update_columns(publication_status: "error", publication_error: "The field CNPJ repeats values.")
    end
    sign_in

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    blocks = css_select("#project-home [id^=project-]").map { |block| block["id"] }.reject { |id| id.end_with?("-title") }
    assert_equal %w[ project-attention project-publication project-tables project-api project-activity ], blocks
    assert_select "#project-attention li", 2
    assert_select "#project-attention li", text: /The publication of Suppliers failed.*The field CNPJ repeats values/m
    assert_select "#project-attention li", text: /1 draft not yet published.*Returns/m
    assert_select "#project-attention a[href=?]", tenant_models_path(project), text: "1 draft not yet published"

    assert_select "#project-publication", text: /Suppliers was not published.*Failed .* ago: The field CNPJ repeats values/m
    suppliers = with_acme { project.models.find_by!(identifier: "suppliers") }
    assert_select "#project-publication a[href=?]", tenant_model_path(project, suppliers), text: "See in Structure"
    assert_select "#project-publication form[action=?][method=post] button[type=submit]", tenant_model_publication_path(project, suppliers), text: "Try again"

    assert_select "#project-tables h2 + p, #project-tables p", text: "1 published, 1 draft"
    assert_select "#project-tables a[href=?]", tenant_models_path(project), text: "Open Structure"
    assert_select "#project-tables a[href=?][aria-label='New table']", tenant_models_path(project, new: 1)
    assert_select "#project-tables li", 3
    assert_select "#project-tables li", text: /Note.*notes.*2 records/m
    assert_select "#project-tables a[href=?]", new_tenant_record_path(project, "notes"), text: "New"
    assert_select "#project-tables a[href=?][aria-label='New record in Note']", new_tenant_record_path(project, "notes")
    assert_select "#project-tables li", text: /Returns.*1 field.*Draft/m
    assert_select "#project-tables li", text: /Suppliers.*Publication failed/m
    assert_select "main a.bg-ui-text, main button.bg-ui-text", count: 0

    assert_select "#project-api input[value=?]", "http://#{tenant_host}/api/projects/#{project.identifier}"
    assert_select "#project-api a[href=?]", tenant_api_reference_path(project, "notes"), text: "API reference"
    assert_select "aside[aria-label='About this project']", text: %r{/api/projects/#{project.identifier}.*Bearer with a 1-hour token\..*Team with access.*1 person in 1 group}m
    assert_select "aside[aria-label='About this project']", text: /Your access/, count: 0

    assert_select "#project-activity li", minimum: 2
    assert_select "#project-activity a[href=?]", tenant_audit_events_path(project: [ project.id ]), text: "See in Activity"

    # Actions of the palette: New table with N (one button per viewport, the keyboard presses the visible one),
    # the API reference (in the body below 1440 px, in the rail from there) and the activity with no key.
    assert_select "#project-tables a[data-command='New table'][data-command-shortcut=N][aria-keyshortcuts=N][href=?]", tenant_models_path(project, new: 1), count: 2
    assert_select "#project-api a[data-command='API reference'][href=?]:not([data-command-shortcut])", tenant_api_reference_path(project, "notes")
    assert_select "aside[aria-label='About this project'] a[data-command='API reference']:not([data-command-shortcut])"
    assert_select "#project-activity a[data-command='See in Activity']:not([data-command-shortcut])"
    assert_equal [ "⌘ K", "N", "C" ], css_select("aside[aria-label='About this project'] li kbd").map(&:text)
    # Copy the API address: beside the reference in the body and in the rail (one shows per viewport).
    address = "http://#{tenant_host}/api/projects/#{project.identifier}"
    assert_select "#project-api [data-clipboard-text-value=?] button[data-command='Copy the API address'][data-command-shortcut=C]", address
    assert_select "aside[aria-label='About this project'] [data-clipboard-text-value=?] button[data-command-shortcut=C]", address
    assert_select "aside[aria-label='About this project'] li", text: /N\s*New table/
  end

  test "an operator who edits her own records sees her tables and access, and nothing of the structure" do
    project = seeded_project
    operator = with_acme do
      notes = publish_model(project, "Note", "notes", owned: true)
      publish_model(project, "Product", "products")
      write(notes, { "title" => "Owner's" })
      member("operator@example.com", [ [ project.identifier, "notes", "read", "own" ], [ project.identifier, "notes", "create", "own" ], [ project.identifier, "notes", "update", "own" ],
                                        [ project.identifier, "products", "read", "all" ] ]).tap { |user| write(notes, { "title" => "Mine" }, actor: user) }
    end
    sign_in email: operator.email

    get tenant_project_url(project, host: tenant_host)

    assert_response :success
    assert_select "main header p", text: "See Product. See, create, and edit their own Note."
    assert_select "#project-tables p", text: "2 tables"
    assert_select "#project-tables li", 2
    assert_select "#project-tables a", text: "1 record"
    assert_select "#project-tables a[href=?]", new_tenant_record_path(project, "notes"), text: "New"
    assert_select "#project-tables a[href=?]", new_tenant_record_path(project, "products"), count: 0
    assert_select "#project-tables a[href=?]", tenant_models_path(project), count: 0
    assert_select "#project-attention, #project-first-steps, #project-publication, #project-api, #project-activity", count: 0
    assert_select "aside[aria-label='About this project']", text: /Your access.*edit their own Note/m
    assert_select "aside[aria-label='About this project']", text: /Team with access/, count: 0
    # Without schema:create nor audit:read: no New table, no key, and no Activity in the palette.
    assert_select "main [data-command], main [data-command-shortcut]", false
    assert_equal [ "⌘ K" ], css_select("aside[aria-label='About this project'] li kbd").map(&:text)
  end

  test "a reader has no New, and an integrator gets the API in the body below 1440 px" do
    project = seeded_project
    with_acme do
      publish_model(project, "Note", "notes")
      member("reader@example.com", [ [ project.identifier, "notes", "read", "all" ] ])
      member("integrator@example.com", [ [ project.identifier, "notes", "read", "all" ], [ "*", "api", "read", "all" ] ])
    end

    sign_in email: "reader@example.com"
    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-tables li", 1
    assert_select "#project-tables a[href=?]", new_tenant_record_path(project, "notes"), count: 0
    assert_select "#project-api", count: 0
    assert_select "[data-command='Copy the API address']", false

    sign_out
    sign_in email: "integrator@example.com"
    get tenant_project_url(project, host: tenant_host)
    assert_select "div.min-\\[90rem\\]\\:hidden #project-api"
    assert_select "#project-api a[href=?]", tenant_api_reference_path(project, "notes")
    assert_select "#project-api [data-clipboard-text-value=?]", "http://#{tenant_host}/api/projects/#{project.identifier}"
    assert_select "aside[aria-label='About this project']", text: /Project API.*Basic with email and password\./m
  end

  test "without a table she reads the block says so, and leads the builder to Structure" do
    project = seeded_project
    with_acme do
      publish_model(project, "Secret", "secrets")
      member("lonely@example.com", [ [ project.identifier, "secrets", "create", "all" ] ])
    end

    sign_in email: "lonely@example.com"
    get tenant_project_url(project, host: tenant_host)
    assert_response :success
    assert_select "#project-tables h3", text: "No table you can read yet"
    assert_select "#project-tables a", count: 0

    sign_out
    with_acme { Organizations::Model.find_by!(identifier: "secrets").update_columns(published_at: nil, publication_status: "draft") }
    with_acme { Organizations::Model.find_by!(identifier: "secrets").destroy }
    sign_in
    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-tables h3", text: "No table you can read yet"
    assert_select "#project-tables a[href=?]", tenant_models_path(project), text: "Open Structure"
    assert_select "#project-tables .max-sm\\:hidden a", text: "Open Structure", count: 0
  end

  test "publication shows a running request without retry, and goes away with nothing running or failed" do
    project = seeded_project
    notes = with_acme { publish_model(project, "Note", "notes") }
    sign_in

    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-publication", count: 0

    with_acme { notes.update_columns(publication_status: "publishing") }
    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-publication", text: /Note is being published/
    assert_select "#project-publication form, #project-publication a", count: 0
    assert_select "#project-tables li", text: /Note.*Publishing/m
  end

  test "try again needs schema:update; a schema reader only sees the error" do
    project = seeded_project
    with_acme do
      project.models.create!(name: "Broken", identifier: "broken").update_columns(publication_status: "error", publication_error: "Boom")
      member("viewer@example.com", [ [ project.identifier, "schema", "read", "all" ] ])
    end
    sign_in email: "viewer@example.com"

    get tenant_project_url(project, host: tenant_host)

    assert_select "#project-publication", text: /Broken was not published/
    assert_select "#project-publication a", text: "See in Structure"
    assert_select "#project-publication form", count: 0
    assert_select "#project-tables a[aria-label='New table']", count: 0
  end

  test "first steps of the project follow its own state and its own dismissal" do
    project = seeded_project
    other = with_acme do
      project.models.create!(name: "Note", identifier: "notes").model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      Organizations::Project.create!(name: "Other").tap { |found| publish_model(found, "Done", "done") }
    end
    sign_in

    get tenant_project_url(project, host: tenant_host)
    cookie = "project_first_steps_dismissed_#{project.identifier}"
    assert_select "#project-first-steps[data-controller=dismiss][data-dismiss-cookie-value=?]", cookie
    assert_select "#project-first-steps li", 3
    assert_select "#project-first-steps li", text: /Create the first table.*Done/m
    assert_select "#project-first-steps li[aria-current=step]", text: /Publish the table/
    assert_select "#project-first-steps li[aria-current=step] a[href=?]", tenant_models_path(project), text: "Open Structure"
    assert_select "#project-first-steps button", text: "Dismiss"

    cookies[Tenant::HomesController::FIRST_STEPS_COOKIE] = "1"
    cookies["project_first_steps_dismissed_#{other.identifier}"] = "1"
    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-first-steps"

    cookies[cookie] = "1"
    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-first-steps", count: 0
    get tenant_project_url(other, host: tenant_host)
    assert_select "#project-first-steps", count: 0
    cookies.delete("project_first_steps_dismissed_#{other.identifier}")
    get tenant_project_url(other, host: tenant_host)
    assert_select "#project-first-steps li[aria-current=step]", text: /Add records/
  end

  test "first steps go away at three of three and for whoever has no schema" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      member("reader@example.com", [ [ project.identifier, "notes", "read", "all" ] ])
      write(notes, { "title" => "First" })
    end
    sign_in
    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-first-steps", count: 0

    sign_out
    with_acme { Organizations::AuditEvent.where(action: "record.created").delete_all }
    sign_in email: "reader@example.com"
    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-first-steps", count: 0
  end

  test "continue lists only this project's tables, Structure and records she may still read" do
    project = seeded_project
    ids = with_acme do
      notes = publish_model(project, "Note", "notes", owned: true)
      others = write(notes, { "title" => "Owner's" })
      user = member("operator@example.com", [ [ project.identifier, "notes", "read", "own" ], [ project.identifier, "notes", "update", "own" ], [ project.identifier, "schema", "read", "all" ] ])
      mine = write(notes, { "title" => "Mine" }, actor: user)
      gone = write(notes, { "title" => "Gone" }, actor: user).tap(&:discard)
      elsewhere = Organizations::Project.create!(name: "Elsewhere")
      far = publish_model(elsewhere, "Far", "far")
      Organizations::Role.find_by!(name: "Role operator@example.com").permissions.create!(project: elsewhere.identifier, resource: "far", action: "read", scope: "all")
      away = write(far, { "title" => "Away" })
      { notes: notes.id, others: others.id, mine: mine.id, gone: gone.id, far: far.id, away: away.id }
    end
    sign_in email: "operator@example.com"
    cookies[:recent_nav] = [
      [ "record:#{ids[:notes]}:#{ids[:mine]}", 1.minute.ago.to_i ], [ "record:#{ids[:notes]}:#{ids[:others]}", 2.minutes.ago.to_i ],
      [ "record:#{ids[:notes]}:#{ids[:gone]}", 3.minutes.ago.to_i ], [ "record:#{ids[:far]}:#{ids[:away]}", 4.minutes.ago.to_i ],
      [ "model_#{ids[:notes]}", 5.minutes.ago.to_i ], [ "models:#{project.identifier}", 6.minutes.ago.to_i ]
    ].to_json

    get tenant_project_url(project, host: tenant_host)

    assert_select "#project-continue li", 3
    assert_select "#project-continue a[href=?]", tenant_record_path(project, "notes", ids[:mine]), text: "Mine"
    assert_select "#project-continue li", text: /Mine.*Record in Note/m
    assert_select "#project-continue a[href=?]", tenant_records_path(project, "notes"), text: "Note"
    assert_select "#project-continue li", text: /Note.*Table/m
    assert_select "#project-continue a[href=?]", tenant_models_path(project)
    assert_select "#project-continue a", text: /Owner's|Gone|Away/, count: 0
  end

  test "continue leaves out the Structure of another project and the old key without a project" do
    project = seeded_project
    other = with_acme { Organizations::Project.create!(name: "Elsewhere") }
    sign_in
    cookies[:recent_nav] = [ [ "models:#{other.identifier}", 1.minute.ago.to_i ], [ "models", 2.minutes.ago.to_i ], [ "models:#{project.identifier}", 3.minutes.ago.to_i ] ].to_json

    get tenant_project_url(project, host: tenant_host)

    assert_select "#project-continue li", 1
    assert_select "#project-continue a[href=?]", tenant_models_path(project)
    assert_select "#project-continue a[href=?]", tenant_models_path(other), count: 0
  end

  test "the team counts the groups of this project and of every project, not the environment's or another project's" do
    project = seeded_project
    with_acme do
      other = Organizations::Project.create!(name: "Elsewhere")
      member("here@example.com", [ [ project.identifier, "schema", "read", "all" ] ])
      member("star@example.com", [ [ "*", "*", "read", "all" ] ])
      member("api@example.com", [ [ "*", "api", "read", "all" ] ])
      member("away@example.com", [ [ other.identifier, "schema", "read", "all" ] ])
    end
    sign_in

    get tenant_project_url(project, host: tenant_host)

    assert_select "aside[aria-label='About this project']", text: /Team with access.*3 people in 3 groups/m
  end

  test "does not record recents from a GET" do
    sign_in

    get tenant_account_url(host: tenant_host)
    get tenant_project_url(seeded_project, host: tenant_host)

    assert_response :success
    assert_select "#project-continue", count: 0
  end

  test "activity lists this project's events only, and only with audit:read" do
    project = seeded_project
    with_acme do
      notes = publish_model(project, "Note", "notes")
      far = publish_model(Organizations::Project.create!(name: "Elsewhere"), "Far", "far")
      write(notes, { "title" => "Here" })
      write(far, { "title" => "There" })
      member("reader@example.com", [ [ project.identifier, "notes", "read", "all" ] ])
    end
    sign_in

    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-activity li", text: /Note #/
    assert_select "#project-activity li", text: /Far #|Elsewhere/, count: 0

    sign_out
    sign_in email: "reader@example.com"
    get tenant_project_url(project, host: tenant_host)
    assert_select "#project-activity", count: 0
  end

  test "the query count does not grow with tables, recents and events" do
    project = seeded_project
    with_acme { seed_tables(project, 1) }
    sign_in
    cookies[:recent_nav] = recent_records(1).to_json
    get tenant_project_url(project, host: tenant_host)
    single = queries { get tenant_project_url(project, host: tenant_host) }

    with_acme { seed_tables(project, 4) }
    cookies[:recent_nav] = recent_records(6).to_json
    get tenant_project_url(project, host: tenant_host)

    assert_operator queries { get tenant_project_url(project, host: tenant_host) }, :<=, single
  end

  test "returns not found for an unknown identifier" do
    sign_in

    get tenant_project_url("a" * 12, host: tenant_host)
    assert_response :not_found
    assert_select "title", text: "Page not found · conectar"
    assert_select "aside#app-shell-sidebar"
    assert_select "nav[aria-label=Breadcrumb] li", count: 1
    assert_select "nav[aria-label=Breadcrumb] [aria-current=page]", text: "Page not found"
    assert_select "main h1", text: "Page not found"
    assert_select "main p kbd", text: "⌘K"
    assert_select "main a[href=?]", tenant_root_path, text: "Back to start"

    get tenant_project_url("a" * 12, host: tenant_host, format: :json)
    assert_response :not_found
    assert_empty response.body

    get tenant_project_url("a" * 12, host: tenant_host, format: :html), headers: { "Accept" => "application/json" }
    assert_response :not_found
    assert_select "main h1", text: "Page not found"
  end

  test "forbids a member without access to the project" do
    project = seeded_project
    with_acme do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end

    sign_in email: "member@example.com"
    get tenant_project_url(project, host: tenant_host)

    assert_response :forbidden
    assert_select "aside#app-shell-sidebar"
    assert_select "main h1", text: "You don't have access to this page"
    assert_select "main a[href=?]", tenant_root_path, text: "Back to start"

    get tenant_project_url(project, host: tenant_host)
    assert_response :forbidden
    assert_select "nav[aria-label=Breadcrumb] [aria-current=page]", text: "You don't have access to this page"
    assert_select "nav[aria-label=Breadcrumb]", text: /Home/, count: 0
    assert_select "main#main h1", text: "You don't have access to this page"
    assert_select "main main", count: 0
    assert_select "main#main a", text: "Back to start"
    assert_select "main#main a[href=?]", tenant_account_path, text: "See your groups"
    assert_select "main#main p", text: /Your access in Acme does not include this page/
  end

  test "does not open a project of another environment" do
    provision_organization(platform_users(:two), "globex")
    other = Tenancy::Record.with_tenant("globex") { Organizations::Project.order(:id).first }
    sign_in

    get tenant_project_url(other, host: tenant_host)

    assert_response :not_found
  ensure
    destroy_tenant "globex"
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in(email: platform_users(:one).email)
    post tenant_login_url(host: tenant_host), params: { email:, password: "password" }
  end

  def seeded_project = with_acme { Organizations::Project.order(:id).first }

  def with_acme(&) = Tenancy::Record.with_tenant("acme", &)

  def owner = Organizations::User.find_by!(email: platform_users(:one).email)

  # A person whose only group carries these grants ([project, resource, action, scope]).
  def member(email, grants)
    role = Organizations::Role.create!(name: "Role #{email}")
    grants.each { |project, resource, action, scope| role.permissions.create!(project:, resource:, action:, scope:) }
    group = Organizations::Group.create!(name: "Group #{email}")
    group.group_roles.create!(role:)
    Organizations::User.create!(first_name: email.split("@").first.capitalize, last_name: "Silva", email:, password: "password", skip_default_group: true).tap do |user|
      user.memberships.create!(group:)
    end
  end

  def publish_model(project, name, identifier, owned: false)
    model = project.models.create!(name:, identifier:, owned:)
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def write(model, payload, actor: owner)
    Current.source = "web"
    record = Organizations::Model::Entry.for(model.reload).new
    assert record.persist_payload(payload, actor:, create: true)
    record
  ensure
    Current.reset
  end

  # `count` more published tables with a record, and as many drafts and failed ones, in the project.
  def seed_tables(project, count)
    count.times do
      n = Organizations::Model.count
      write(publish_model(project, "Table #{n}", "table_#{n}"), { "title" => "Row #{n}" })
      project.models.create!(name: "Draft #{n}", identifier: "draft_#{n}")
      project.models.create!(name: "Failed #{n}", identifier: "failed_#{n}").update_columns(publication_status: "error", publication_error: "Boom")
    end
  end

  def recent_records(count)
    with_acme do
      Organizations::Model.live.order(:id).flat_map do |model|
        Organizations::Model::Entry.for(model).pluck(:id).map { |id| [ "record:#{model.id}:#{id}", 1.minute.ago.to_i ] }
      end.first(count)
    end
  end

  def queries
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end
end
