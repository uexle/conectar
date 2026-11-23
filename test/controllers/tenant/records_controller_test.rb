require "test_helper"
require "turbo/broadcastable/test_helper"

class Tenant::RecordsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include Turbo::Broadcastable::TestHelper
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
    get tenant_records_url(project, "notes")

    assert_redirected_to tenant_login_url(host: tenant_host)
  end

  test "lists a published model" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }

    get tenant_records_url(project, "notes", host: tenant_host)
    assert_response :success
    assert_select "title", text: "Note · conectar"
    assert_select "nav[aria-label=Breadcrumb] [aria-current=page]", text: "Note", count: 1
    assert_select "nav[aria-label=Breadcrumb] a", text: "Note", count: 0
  end

  test "copy the API address: the grid's with its query, the record's in the panel and on its page" do
    sign_in_tenant
    project = seeded_project
    id = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      notes_class(project).create!(title: "One", status: "open").id
    end
    base = "http://#{tenant_host}/api/projects/#{project.identifier}/notes"
    copy = ->(scope = "") { css_select("#{scope} [data-clipboard-text-value] button[data-command='Copy the API address'][data-command-shortcut=C][aria-keyshortcuts=C]") }

    get tenant_records_url(project, "notes", host: tenant_host)
    assert_select "header [data-clipboard-text-value=?]", base
    assert_equal 1, copy.("header").size

    get tenant_records_url(project, "notes", host: tenant_host, q: "On", filter: { status: %w[ open bogus ], amount: %w[ 1 ] }, sort: "title", dir: "desc", page: "2", density: "compact")
    assert_select "header [data-clipboard-text-value=?]", "#{base}?dir=desc&filter%5Bstatus%5D%5B%5D=open&q=On&sort=title"

    # With the record open the panel's copy is the view's; the grid's steps aside while a side panel is open.
    get tenant_records_url(project, "notes", host: tenant_host, record: id, q: "On")
    assert_select "header .group-has-\\[\\[data-side-panel\\]\\:not\\(\\:empty\\)\\]\\/shell\\:hidden[data-clipboard-text-value=?]", "#{base}?q=On"
    assert_select "##{RecordPanel::FRAME} header [data-clipboard-text-value=?]", "#{base}/#{id}"
    assert_equal 1, copy.("##{RecordPanel::FRAME} header").size
    assert_select "[data-command='New record'][aria-keyshortcuts=N]", count: 1
    assert_select "#record_panel [data-command=Edit][aria-keyshortcuts=E]", count: 1
    assert_select "#record_panel a[data-command='Open page']"

    # The record's page: in the header below xl, in the rail's API block from xl.
    get tenant_record_url(project, "notes", id, host: tenant_host)
    assert_select "main header .xl\\:hidden[data-clipboard-text-value=?]", "#{base}/#{id}"
    assert_select "aside [data-clipboard-text-value=?]", "#{base}/#{id}"
    assert_select "aside[aria-label='#{I18n.t("record_page.context")}'] li", text: /C\s*Copy the API address/
  end

  test "copy the API address needs the api permission" do
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      own_reader(model, action: "read", scope: "all")
      notes_class(project).create!(title: "One", status: "open")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    id = Tenancy::Record.with_tenant("acme") { notes_class(project).first.id }

    get tenant_records_url(project, "notes", host: tenant_host, record: id)
    assert_response :success
    assert_select "[data-clipboard-text-value*='/api/'], [data-command='Copy the API address'], [data-command-shortcut=C]", false

    get tenant_record_url(project, "notes", id, host: tenant_host)
    assert_select "[data-command='Copy the API address']", false
  end

  test "index shows the attached file name" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_assets(project) }

    post tenant_records_url(project, "assets", host: tenant_host),
      params: { record: { photo: uploaded_file("photo.png", "image/png", mini_png) } }
    assert_response :redirect

    get tenant_records_url(project, "assets", host: tenant_host)
    assert_response :success
    assert_select "td", text: "photo.png"
  end

  test "index shows the related record label not the foreign key" do
    sign_in_tenant
    project = seeded_project
    customer = Tenancy::Record.with_tenant("acme") do
      publish_customers_orders(project)
      row = Organizations::Model::Entry.for(project.models.find_by!(identifier: "customers")).create!
      Organizations::Model::Entry.for(project.models.find_by!(identifier: "orders")).create!(customer_id: row.id)
      row
    end

    get tenant_records_url(project, "orders", host: tenant_host)
    assert_response :success
    assert_select "td", text: "Customer #{customer.id}"
  end

  test "names the record by the display field in chips, choices, title and breadcrumb" do
    sign_in_tenant
    project = seeded_project
    customer, order, code = Tenancy::Record.with_tenant("acme") do
      customers = project.models.create!(name: "Customer", identifier: "customers")
      code = customers.model_attributes.create!(name: "Code", identifier: "code", kind: "integer")
      customers.model_attributes.create!(name: "Name", identifier: "name", kind: "text")
      publish_model(customers)
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(name: "Customer", identifier: "customer", kind: "relation",
                                      cardinality: "n_to_one", related_model: customers)
      publish_model(orders)
      row = Organizations::Model::Entry.for(customers).create!(name: "Acme Ltd", code: 1234)
      [ row, orders_class(project).create!(customer_id: row.id), code ]
    end

    get tenant_records_url(project, "orders", host: tenant_host)
    assert_select "td", text: "Acme Ltd"
    get tenant_record_relation_choices_url(project, "orders", host: tenant_host, attribute: "customer", mode: "pick", q: "acme")
    assert_select "[role=option]", text: /Acme Ltd/
    get tenant_record_url(project, "customers", customer, host: tenant_host)
    assert_select "title", text: "Acme Ltd · conectar"

    Tenancy::Record.with_tenant("acme") { project.models.find_by!(identifier: "customers").update!(display_attribute_id: code.id) }

    get tenant_record_url(project, "orders", order, host: tenant_host)
    assert_select "a", text: "1,234"
    get tenant_record_url(project, "customers", customer, host: tenant_host)
    assert_select "title", text: "1,234 · conectar"
    assert_select "nav li", text: "1,234"
  end

  test "index filters enumeration and matches an exact integer" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      notes_class(project).create!(title: "Three", status: "open", amount: 3)
      notes_class(project).create!(title: "Thirteen", status: "closed", amount: 13)
    end

    get tenant_records_url(project, "notes", host: tenant_host), params: { filter: "open" }
    assert_response :success
    assert_select "td", text: "Three"
    assert_select "td", text: "Thirteen", count: 0

    get tenant_records_url(project, "notes", host: tenant_host), params: { q: "3" }
    assert_response :success
    assert_select "td", text: "Three"
    assert_select "td", text: "Thirteen", count: 0
  end

  test "index shows the owner name and the n-to-n count" do
    sign_in_tenant
    project = seeded_project
    owner_name = nil
    Tenancy::Record.with_tenant("acme") do
      publish_notes(project, owned: true)
      owner = Organizations::User.order(:id).first
      owner_name = owner.name
      notes_class(project).create!(title: "Owned", status: "open", owned_by_id: owner.id)

      doctors, patients, = publish_doctors_patients(project)
      doctor_class = Organizations::Model::Entry.for(doctors)
      patient_class = Organizations::Model::Entry.for(patients)
      doctor = doctor_class.create!
      first = patient_class.create!
      second = patient_class.create!
      doctor.replace_links!(doctor_class.link_rules.first, [ first.id, second.id ], actor: owner)
    end

    get tenant_records_url(project, "notes", host: tenant_host)
    assert_response :success
    assert_select "td", text: owner_name

    get tenant_records_url(project, "doctors", host: tenant_host)
    assert_response :success
    assert_select "td", text: "2"
  end

  test "index is a grid with a type icon per header and a cell per type that edits in place" do
    sign_in_tenant
    project = seeded_project
    record = Tenancy::Record.with_tenant("acme") do
      publish_backlog(project)
      backlog_class(project).create!(title: "Ship", priority: 1234, status: "open", urgent: false)
    end

    get tenant_records_url(project, "backlog", host: tenant_host)
    assert_response :success
    assert_select "[data-controller=collection] table" do
      assert_select "th", 6
      assert_select "th:first-child input[type=checkbox][aria-label=?][data-bulk-selection-target=all]", "Select all on this page"
      assert_select "th[data-column=id] svg"
      assert_select "th[data-column=priority].text-right a", text: "Priority"
      assert_select "th[data-column=title] a", text: "Title"
      assert_select "th[data-column=status] a", text: "Status"
      assert_select "th[data-column=urgent] a", text: "Urgent"
      assert_select "th[data-column=id][aria-sort=ascending]"
      panel = tenant_records_path(project, "backlog", record: record.id)
      assert_select "td a[href='#{panel}'][data-turbo-frame=record_panel][data-turbo-action=advance]", text: record.id.to_s
      assert_select "tbody tr[data-record-id='#{record.id}'] td[tabindex='0'][data-editor=open]", 1
      assert_select "td[data-editor=inline] template form[action=?]", tenant_record_path(project, "backlog", record) do
        assert_select "input[type=hidden][name=surface][value=cell]"
        assert_select "input[name='record[title]']"
      end
      assert_select "td[data-editor=boolean] template form input[type=hidden][name='record[urgent]'][value=true]"
      assert_select "td.text-right [data-display]", text: "1,234"
      assert_select "td [data-display]", text: "open"
      assert_select "td [data-display]", text: "No"
    end
    assert_select "[data-controller=collection] form[role=search] ~ div.ml-auto a", text: "New record"
    assert_select "nav[aria-label=Views] a", 1
    assert_select "nav[aria-label=Views] a[aria-current=page][href='#{tenant_records_path(project, "backlog")}']", text: /\AAll /
    assert_select "#main dialog", 1
    assert_select "#main [data-title-one='Edit 1 record'][data-title-other='Edit %{count} records'] dialog h2", text: "Edit field"
    assert_select "[data-listing-destroy]", 0
    assert_select "a[href*='/edit']", 0
  end

  test "index filters by any value of one attribute and every attribute, and ignores what it does not know" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_backlog(project)
      backlog_class(project).create!(title: "Open urgent", status: "open", urgent: true)
      backlog_class(project).create!(title: "Closed urgent", status: "closed", urgent: true)
      backlog_class(project).create!(title: "Open calm", status: "open", urgent: false)
    end
    url = tenant_records_url(project, "backlog", host: tenant_host)

    get url, params: { filter: { status: %w[ open closed ], urgent: [ "true" ] } }
    assert_response :success
    assert_equal [ "Open urgent", "Closed urgent" ], grid_titles
    assert_select "[data-filter=status]", text: /Status: open, closed/
    assert_select "[data-filter=urgent]", text: /Urgent: Yes/
    assert_select "[data-filter=urgent] a[aria-label='Remove the Urgent filter'][href=?]",
      "#{tenant_records_path(project, "backlog")}?#{{ filter: { status: %w[ open closed ] } }.to_query}"
    assert_select "[data-controller=collection] [role=menu] a[role=menuitem][aria-current=true]", 3
    assert_select "[data-controller=collection] [role=menu] a[role=menuitem]", text: "Urgent: No"

    get url, params: { filter: { status: [ "open" ] } }
    assert_equal [ "Open urgent", "Open calm" ], grid_titles

    get url, params: { filter: { title: [ "Open calm" ], status: [ "nope" ] }, sort: "nope", dir: "sideways" }
    assert_response :success
    assert_equal [ "Open urgent", "Closed urgent", "Open calm" ], grid_titles
    assert_select "[data-filter]", 0
  end

  test "a column header sorts ascending, then descending, then back to the default" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_backlog(project)
      backlog_class(project).create!(title: "Beta")
      backlog_class(project).create!(title: "Alpha")
    end
    path = tenant_records_path(project, "backlog")

    get tenant_records_url(project, "backlog", host: tenant_host)
    assert_select "th[data-column=title] a[href=?]", "#{path}?dir=asc&sort=title"
    assert_select "th[aria-sort]", 1

    get tenant_records_url(project, "backlog", host: tenant_host), params: { sort: "title", dir: "asc" }
    assert_equal %w[ Alpha Beta ], grid_titles
    assert_select "th[data-column=title][aria-sort=ascending] a[href=?]", "#{path}?dir=desc&sort=title"

    get tenant_records_url(project, "backlog", host: tenant_host), params: { sort: "title", dir: "desc" }
    assert_equal %w[ Beta Alpha ], grid_titles
    assert_select "th[data-column=title][aria-sort=descending] a[href=?]", path
  end

  test "pages of 20 keep the search, filters and order, and changing them goes back to the first page" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_backlog(project)
      25.times { |index| backlog_class(project).create!(title: "Task #{index}", status: "open") }
    end
    query = { q: "Task", filter: { status: [ "open" ] }, sort: "title", dir: "desc" }

    get tenant_records_url(project, "backlog", host: tenant_host), params: query.merge(page: 2)
    assert_response :success
    assert_select "tbody tr", 5
    assert_select "p", text: "21–25 of 25"
    assert_select "nav[aria-label] a[href=?]", "#{tenant_records_path(project, "backlog")}?#{query.to_query}"
    assert_select "input[type=hidden][name='filter[status][]'][value=open]"
    assert_select "input[type=hidden][name=sort][value=title]"
    assert_select "input[type=search][name=q][value=Task]"
    assert_select "th a[href*='page=']", 0
    assert_select "[data-controller=collection] [role=menu] a[href*='page=']", 0
  end

  test "an empty model offers new and a search without results offers to clear it" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_backlog(project)
    end

    get tenant_records_url(project, "backlog", host: tenant_host)
    assert_response :success
    assert_select "table", 0
    assert_select "h2", text: "No Backlog records yet"
    assert_select "a[href=?][data-turbo-frame=record_panel][data-command='New record'][aria-keyshortcuts=N]", tenant_records_path(project, "backlog", record: "new"), text: "New record", count: 1

    Tenancy::Record.with_tenant("acme") { backlog_class(project).create!(title: "Ship") }
    get tenant_records_url(project, "backlog", host: tenant_host), params: { q: "nothing" }
    assert_select "table", 0
    assert_select "h2", text: "No records match"
    assert_select "a[href=?]", tenant_records_path(project, "backlog"), text: "Clear filters"
  end

  test "creates a record" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }

    assert_difference -> { Tenancy::Record.with_tenant("acme") { notes_class(project).count } }, 1 do
      post tenant_records_url(project, "notes", host: tenant_host),
        params: { record: { title: "Hello", status: "open", amount: "2" } }
    end
    record = Tenancy::Record.with_tenant("acme") { notes_class(project).find_by!(title: "Hello") }
    assert_redirected_to tenant_record_url(project, "notes", record, host: tenant_host)
  end

  test "updates a record on the page" do
    sign_in_tenant
    project = seeded_project
    record = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      Organizations::Model::Entry.for(model).create!(title: "Hello", status: "open", amount: 2)
    end

    patch tenant_record_url(project, "notes", record, host: tenant_host, sort: "amount", dir: "desc"),
      params: { record: { title: "Later", status: "closed", amount: "4" } }
    assert_redirected_to tenant_record_url(project, "notes", record, host: tenant_host, sort: "amount", dir: "desc")
    Tenancy::Record.with_tenant("acme") { assert_equal "Later", record.reload.title }
  end

  test "the standalone record page shares its layout across reading, editing and creation" do
    sign_in_tenant
    project = seeded_project
    record = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      Organizations::Model::Entry.for(model).create!(title: "Hello", status: "open", amount: 2)
    end

    get tenant_record_url(project, "notes", record, host: tenant_host)
    assert_response :success
    assert_select "title", text: "Hello · conectar"
    assert_select "main section[aria-labelledby=record-page-title]" do
      assert_select "h1#record-page-title", text: "Hello"
      assert_select "a[data-turbo-frame=_top].bg-transparent", count: 0
      assert_select "a[href=?][aria-label='Back to the list']", tenant_records_path(project, "notes", record: record.id)
      assert_select "a[href=?]", edit_tenant_record_path(project, "notes", record), text: /Edit\s*E/
      assert_select "dd", text: "Hello"
      assert_select "button", text: "Delete"
      assert_select "input[name=surface]", count: 0
    end

    get edit_tenant_record_url(project, "notes", record, host: tenant_host)
    assert_response :success
    assert_select "main form[action=?] input[name=_method][value=patch]", tenant_record_path(project, "notes", record)
    assert_select "input[name='record[title]'][value=Hello]"
    assert_select "input[name=surface]", count: 0
    assert_select "a[href=?]", tenant_record_path(project, "notes", record), text: "Discard"

    patch tenant_record_url(project, "notes", record, host: tenant_host), params: { record: { title: "" } }
    assert_response :unprocessable_entity
    assert_select "main form[action=?]", tenant_record_path(project, "notes", record)
    assert_select "h1#record-page-title", text: "Hello"
    assert_select "title", text: "Hello · conectar"
    assert_select "#record_title-error"

    get new_tenant_record_url(project, "notes", host: tenant_host)
    assert_response :success
    assert_select "main form[action=?][method=post]", tenant_records_path(project, "notes")
    assert_select "input[name=continue]", count: 0
    assert_select "a[href=?]", tenant_records_path(project, "notes"), text: "Cancel"
  end

  test "record page arrows follow the filtered read scope and break sort ties by id" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      member = own_reader(model, action: "read")
      owner = Organizations::User.order(:id).first
      klass = Organizations::Model::Entry.for(model)
      row = ->(title, status: "open", user: member) do
        klass.create!(title:, status:, amount: 5, owned_by: user)
      end
      first = row.call("Ship first")
      row.call("Ship from another owner", user: owner)
      row.call("Ship discarded").discard
      row.call("Ship closed", status: "closed")
      row.call("Unrelated")
      last = row.call("Ship last")
      { first: first.id, last: last.id, member: member.email }
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }

    query = { sort: "amount", dir: "desc", q: "Ship", filter: { status: [ "open" ] } }
    get tenant_record_url(project, "notes", ids[:last], host: tenant_host, **query, page: 2)
    assert_response :success
    assert_select "button[aria-label='Previous record'][disabled]"
    assert_select "a[aria-label='Next record'][href=?]", tenant_record_path(project, "notes", ids[:first], **query)
    assert_select "a[aria-label='Back to the list'][href=?]", tenant_records_path(project, "notes", **query, record: ids[:last])
    assert_select "a[aria-label='Edit'], button[aria-label='Record actions']", count: 0

    get tenant_record_url(project, "notes", ids[:first], host: tenant_host, **query)
    assert_select "a[aria-label='Previous record'][href=?]", tenant_record_path(project, "notes", ids[:last], **query)
    assert_select "button[aria-label='Next record'][disabled]"

    get tenant_record_url(project, "notes", ids[:first], host: tenant_host, q: "excluded")
    assert_response :success
    assert_select "button[aria-label='Previous record'][disabled]"
    assert_select "button[aria-label='Next record'][disabled]"
  end

  test "relation tabs and their search show the same read-only table" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, orders = publish_customers_orders(project)
      customer = Organizations::Model::Entry.for(customers).create!
      order = Organizations::Model::Entry.for(orders).create!(customer_id: customer.id)
      { customer: customer.id, order: order.id }
    end

    get tenant_record_url(project, "customers", ids[:customer], host: tenant_host, sort: "id")
    assert_response :success
    assert_select "turbo-frame#record_page_relations[target=_top]" do
      assert_select "nav a[aria-current=page][href=?][data-turbo-frame=record_page_relations][data-turbo-action=advance]",
        tenant_record_path(project, "customers", ids[:customer], sort: "id", tab: "orders")
    end
    assert_select "table[aria-label='Related records'] tbody tr", count: 1 do
      assert_select "a[href=?]", tenant_record_path(project, "orders", ids[:order])
      assert_select "button, input", count: 0
    end

    search = tenant_record_relation_choices_url(project, "customers", host: tenant_host,
      mode: "inverse", source_identifier: "orders", column: "customer_id", record_id: ids[:customer], view: "table")
    get search, params: { q: ids[:order] }
    assert_response :success
    assert_select "table[aria-label='Related records'] tbody tr", count: 1

    get search, params: { q: "excluded" }
    assert_response :success
    assert_select "table", count: 0
    assert_select "h2", text: I18n.t("tenant_records.choice_none")
  end

  test "links to the same table retain the grid query through the breadcrumb and relation search" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = project.models.create!(identifier: "tasks", name: "Task")
      model.model_attributes.create!(identifier: "title", name: "Title", kind: "text")
      model.model_attributes.create!(identifier: "parent", name: "Parent", kind: "relation",
        cardinality: "n_to_one", related_model: model)
      publish_model(model)
      klass = Organizations::Model::Entry.for(model)
      parent = klass.create!(title: "Parent")
      child = klass.create!(title: "Child", parent_id: parent.id)
      { parent: parent.id, child: child.id }
    end

    query = { q: "Child", filter: { status: [ "open" ] }, sort: "title", dir: "desc" }
    get tenant_record_url(project, "tasks", ids[:child], host: tenant_host, **query)
    assert_response :success
    assert_select "nav a[href=?]", tenant_records_path(project, "tasks", record: ids[:child], **query), text: "Task"
    assert_select "dd a[href=?]", tenant_record_path(project, "tasks", ids[:parent], **query), text: "Parent"

    get tenant_record_url(project, "tasks", ids[:parent], host: tenant_host, **query)
    assert_response :success
    child_path = tenant_record_path(project, "tasks", ids[:child], **query)
    assert_select "table tbody a[href=?]", child_path

    get tenant_record_relation_choices_url(project, "tasks", host: tenant_host, view: "table", mode: "inverse",
      source_identifier: "tasks", column: "parent_id", record_id: ids[:parent], listing: query, q: ids[:child])
    assert_response :success
    assert_select "table tbody a[href=?]", child_path
  end

  test "a form writes only the applied attributes, never the id, the owner or a draft" do
    sign_in_tenant
    project = seeded_project
    record = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      model.model_attributes.create!(name: "Draft", identifier: "draft", kind: "text")
      Organizations::Model::Entry.for(model).create!(title: "Hello", status: "open", owned_by_id: Organizations::User.order(:id).first.id)
    end
    owner = record.owned_by_id

    patch tenant_record_url(project, "notes", record, host: tenant_host),
      params: { record: { title: "Later", id: record.id + 100, owned_by_id: owner + 100, draft: "x" } }
    assert_redirected_to tenant_record_url(project, "notes", record, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert_equal "Later", record.reload.title
      assert_equal owner, record.owned_by_id
      assert_not notes_class(project).exists?(record.id + 100)
      assert_not notes_class(project).column_names.include?("draft")
    end
  end

  test "deleting sends the record to the trash and Undo brings it back" do
    sign_in_tenant
    project = seeded_project
    record = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      Organizations::Model::Entry.for(model).create!(title: "Hello", status: "open")
    end

    get tenant_record_url(project, "notes", record, host: tenant_host)
    assert_select "form[action=?] input[name=_method][value=delete]", tenant_record_path(project, "notes", record)
    assert_select "dialog p", text: "Delete this record?", count: 0

    delete tenant_record_url(project, "notes", record, host: tenant_host, sort: "title")
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, sort: "title")
    restore_path = restore_tenant_record_path(project, "notes", record, sort: "title")
    assert_equal restore_path, flash[:undo]["href"]
    follow_redirect!
    assert_select "#toasts [role=status]", text: /Deleted/ do
      assert_select "form[action=?][method=post] button", restore_path, text: "Undo"
    end
    assert_not_includes grid_titles, "Hello"
    Tenancy::Record.with_tenant("acme") do
      assert_not notes_class(project).exists?(record.id)
      assert notes_class(project).discarded.exists?(record.id)
    end

    get tenant_record_url(project, "notes", record, host: tenant_host)
    assert_response :not_found
    get tenant_records_url(project, "notes", host: tenant_host, record: record.id)
    assert_select "turbo-frame#record_panel h2", text: "Record not found"
    patch tenant_record_url(project, "notes", record, host: tenant_host), params: { record: { title: "Back" } }
    assert_response :not_found

    post restore_path
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, sort: "title", record: record.id)
    assert_equal "Restored", flash[:notice]
    Tenancy::Record.with_tenant("acme") { assert_equal "Hello", notes_class(project).find(record.id).title }

    post restore_path
    assert_response :not_found
  end

  test "Undo asks for the delete permission and its scope again" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      owner = Organizations::User.order(:id).first
      klass = Organizations::Model::Entry.for(model)
      theirs = klass.create!(title: "Theirs", status: "open", owned_by_id: owner.id)
      reader = own_reader(model, email: "reader@example.com", action: "read", scope: "all")
      member = own_reader(model)
      mine = klass.create!(title: "Mine", status: "open", owned_by_id: member.id)
      [ theirs, mine ].each { |record| assert record.discard }
      { theirs: theirs.id, mine: mine.id, reader: reader.email, member: member.email }
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:reader], password: "password" }
    post restore_tenant_record_url(project, "notes", ids[:theirs], host: tenant_host)
    assert_response :forbidden

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }
    post restore_tenant_record_url(project, "notes", ids[:theirs], host: tenant_host)
    assert_response :not_found
    post restore_tenant_record_url(project, "notes", ids[:mine], host: tenant_host)
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, record: ids[:mine])

    Tenancy::Record.with_tenant("acme") do
      assert notes_class(project).discarded.exists?(ids[:theirs])
      assert notes_class(project).exists?(ids[:mine])
    end
  end

  test "a value held by a record in the trash is still taken" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      assert Organizations::Model::Entry.for(model).create!(title: "Kept", status: "open").discard
    end

    post tenant_records_url(project, "notes", host: tenant_host), params: { record: { title: "Kept", status: "open" } }
    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") { assert_equal 1, notes_class(project).with_discarded.count }
  end

  test "Undo refuses an order whose customer went to the trash after it" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, orders = publish_customers_orders(project)
      customer = Organizations::Model::Entry.for(customers).create!
      order = Organizations::Model::Entry.for(orders).create!(customer_id: customer.id)
      assert order.discard
      assert customer.discard
      { order: order.id }
    end

    post restore_tenant_record_url(project, "orders", ids[:order], host: tenant_host)
    assert_redirected_to tenant_records_url(project, "orders", host: tenant_host)
    assert_match(/deleted record/, flash[:alert].to_s)
    Tenancy::Record.with_tenant("acme") { assert orders_class(project).discarded.exists?(ids[:order]) }
  end

  test "returns not found for a draft model and forbidden without permission" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Draft", identifier: "drafts") }

    get tenant_records_url(project, "drafts", host: tenant_host)
    assert_response :not_found

    Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    delete tenant_logout_url(host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    get tenant_records_url(project, "notes", host: tenant_host)
    assert_response :forbidden
  end

  test "hides another owners row from own scope and ignores owned_by_id on create" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(model)
      klass = Organizations::Model::Entry.for(model)
      hidden = klass.create!(title: "Secret", status: "open", owned_by_id: owner.id)
      { hidden: hidden.id, member: member.email, owner: owner.id }
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }

    get tenant_record_url(project, "notes", ids[:hidden], host: tenant_host)
    assert_response :not_found

    post tenant_records_url(project, "notes", host: tenant_host),
      params: { record: { title: "Mine", status: "open", owned_by_id: ids[:owner] } }
    created = Tenancy::Record.with_tenant("acme") { notes_class(project).find_by!(title: "Mine") }
    member_id = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: ids[:member]).id }
    assert_equal member_id, created.owned_by_id
    assert_not_equal ids[:owner], created.owned_by_id

    patch tenant_record_url(project, "notes", created, host: tenant_host),
      params: { record: { title: "Mine", status: "open", owned_by_id: ids[:owner] } }
    Tenancy::Record.with_tenant("acme") { assert_equal member_id, created.reload.owned_by_id }
  end

  test "refuses writes when the role can only read" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      record = Organizations::Model::Entry.for(model).create!(title: "Hello", status: "open")
      role = Organizations::Role.create!(name: "Note reader")
      role.permissions.create!(project: project.identifier, resource: "notes", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Note readers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Mem", last_name: "Ber", email: "reader@example.com", password: "password",
        skip_default_group: true
      )
      user.memberships.create!(group:)
      { record: record.id, email: user.email }
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:email], password: "password" }

    get tenant_records_url(project, "notes", host: tenant_host)
    assert_response :success
    assert_select "tbody tr", 1
    assert_select "a", text: "New record", count: 0

    post tenant_records_url(project, "notes", host: tenant_host),
      params: { record: { title: "Nope", status: "open" } }
    assert_response :forbidden

    patch tenant_record_url(project, "notes", ids[:record], host: tenant_host),
      params: { record: { title: "Nope", status: "open" } }
    assert_response :forbidden

    delete tenant_record_url(project, "notes", ids[:record], host: tenant_host)
    assert_response :forbidden
    Tenancy::Record.with_tenant("acme") { assert notes_class(project).exists?(ids[:record]) }
  end

  test "creates an order with a visible customer and shows the inverse" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, = publish_customers_orders(project)
      customer = Organizations::Model::Entry.for(customers).create!
      { customer: customer.id }
    end

    get new_tenant_record_url(project, "orders", host: tenant_host)
    assert_select "input[type=hidden][name='record[customer_id]']"
    assert_select "input[role=combobox]"

    post tenant_records_url(project, "orders", host: tenant_host),
      params: { record: { customer_id: ids[:customer] } }
    order = Tenancy::Record.with_tenant("acme") { orders_class(project).first }
    assert_redirected_to tenant_record_url(project, "orders", order, host: tenant_host)

    get tenant_record_url(project, "orders", order, host: tenant_host)
    assert_select "a", text: /Customer #{ids[:customer]}/

    get tenant_record_url(project, "customers", ids[:customer], host: tenant_host, tab: "orders")
    assert_select "nav a[aria-current=page]", text: "Order"
    assert_select "a", text: /Order #{order.id}/
  end

  test "ignores a related id outside visible_to" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, orders = publish_customers_orders(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(orders, email: "clerk@example.com")
      own_reader(customers, user: member)
      hidden = Organizations::Model::Entry.for(customers).create!(owned_by_id: owner.id)
      { hidden: hidden.id, member: member.email }
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }

    post tenant_records_url(project, "orders", host: tenant_host),
      params: { record: { customer_id: ids[:hidden] } }
    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") { assert_equal 0, orders_class(project).count }
  end

  test "refuses to destroy a customer that an order still points at" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, orders = publish_customers_orders(project)
      customer = Organizations::Model::Entry.for(customers).create!
      Organizations::Model::Entry.for(orders).create!(customer_id: customer.id)
      { customer: customer.id }
    end

    delete tenant_record_url(project, "customers", ids[:customer], host: tenant_host)
    assert_redirected_to tenant_record_url(project, "customers", ids[:customer], host: tenant_host)
    assert flash[:alert].present?
    Tenancy::Record.with_tenant("acme") { assert Organizations::Model::Entry.for(project.models.find_by!(identifier: "customers")).exists?(ids[:customer]) }
  end

  test "links patients from a doctor and offers new on the junction" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      doctors, patients, junction = publish_doctors_patients(project)
      doctor = Organizations::Model::Entry.for(doctors).create!
      patient = Organizations::Model::Entry.for(patients).create!
      { doctor: doctor.id, patient: patient.id, junction: junction.identifier }
    end

    get tenant_records_url(project, ids[:junction], host: tenant_host)
    assert_select "a[href='#{tenant_records_path(project, ids[:junction], record: "new")}']", text: "New record"

    get new_tenant_record_url(project, ids[:junction], host: tenant_host)
    assert_select "input[type=hidden][name='record[doctor_id]']"
    assert_select "input[type=hidden][name='record[patient_id]']"

    patch tenant_record_url(project, "doctors", ids[:doctor], host: tenant_host),
      params: { record: { patients_add_ids: [ ids[:patient] ] } }
    assert_redirected_to tenant_record_url(project, "doctors", ids[:doctor], host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      junction = project.models.find_by!(identifier: ids[:junction])
      assert_equal 1, Organizations::Model::Entry.for(junction).count
    end

    get tenant_record_url(project, "doctors", ids[:doctor], host: tenant_host, tab: "patients")
    assert_select "a", text: /Patient #{ids[:patient]}/

    get tenant_records_url(project, "doctors", host: tenant_host, record: ids[:doctor], tab: "patients")
    assert_select "#record_panel a[href=?][data-turbo-frame=_top]", tenant_record_path(project, "patients", ids[:patient])
    other = Tenancy::Record.with_tenant("acme") { Organizations::Model::Entry.for(project.models.find_by!(identifier: "patients")).create!.id }
    get tenant_record_url(project, "doctors", ids[:doctor], host: tenant_host, tab: "patients")
    assert_select "a", text: /Patient #{other}/, count: 0

    patch tenant_record_url(project, "doctors", ids[:doctor], host: tenant_host),
      params: { record: { patients_remove_ids: [ ids[:patient] ] } }
    Tenancy::Record.with_tenant("acme") do
      junction = project.models.find_by!(identifier: ids[:junction])
      assert_equal 0, Organizations::Model::Entry.for(junction).count
    end
  end

  test "persists extra attributes on the junction" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      doctors, patients, junction = publish_doctors_patients(project)
      junction.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
      publish_model(junction.reload)
      doctor = Organizations::Model::Entry.for(doctors).create!
      patient = Organizations::Model::Entry.for(patients).create!
      { doctor: doctor.id, patient: patient.id, junction: junction.identifier }
    end

    post tenant_records_url(project, ids[:junction], host: tenant_host),
      params: { record: { doctor_id: ids[:doctor], patient_id: ids[:patient], starts_at: "2026-01-15T10:00:00" } }
    row = Tenancy::Record.with_tenant("acme") do
      Organizations::Model::Entry.for(project.models.find_by!(identifier: ids[:junction])).last
    end
    assert_redirected_to tenant_record_url(project, ids[:junction], row, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert row.reload.starts_at.present? }

    patch tenant_record_url(project, "doctors", ids[:doctor], host: tenant_host),
      params: { record: { patients_ids: [ ids[:patient] ] } }
    Tenancy::Record.with_tenant("acme") do
      assert_equal 1, Organizations::Model::Entry.for(project.models.find_by!(identifier: ids[:junction])).count
    end
  end

  test "rejects an inverse column that is not the relation" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, orders = publish_customers_orders(project)
      customer = Organizations::Model::Entry.for(customers).create!
      Organizations::Model::Entry.for(orders).create!(customer_id: customer.id)
      { customer: customer.id }
    end

    get tenant_record_relation_choices_url(project, "customers", host: tenant_host,
      mode: "inverse", source_identifier: "orders", column: "id", record_id: ids[:customer])
    assert_response :not_found
  end

  test "one-to-one new omits a target already taken" do
    sign_in_tenant
    project = seeded_project
    taken = Tenancy::Record.with_tenant("acme") do
      people = project.models.create!(name: "Person", identifier: "people")
      publish_model(people)
      passports = project.models.create!(name: "Passport", identifier: "passports")
      passports.model_attributes.create!(
        name: "Person", identifier: "person", kind: "relation",
        cardinality: "one_to_one", related_model: people, required: true
      )
      publish_model(passports)
      person = Organizations::Model::Entry.for(people).create!
      Organizations::Model::Entry.for(passports).create!(person_id: person.id)
      person.id
    end

    get tenant_record_relation_choices_url(project, "passports", host: tenant_host, attribute: "person", mode: "pick")
    assert_response :success
    assert_select "button", text: /Person #{taken}/, count: 0
  end

  test "edit modal frame loads a picker without dumping every related row" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      doctors, patients, = publish_doctors_patients(project)
      doctor = Organizations::Model::Entry.for(doctors).create!
      Organizations::Model::Entry.for(patients).create!
      extra = Organizations::Model::Entry.for(patients).create!
      { doctor: doctor.id, extra: extra.id }
    end

    get edit_tenant_record_url(project, "doctors", ids[:doctor], host: tenant_host),
      headers: { "Turbo-Frame" => "tenant-records-doctors-form" }
    assert_response :success
    assert_select "input[role=combobox]"
    assert_select "[role=option]", text: /Patient #{ids[:extra]}/, count: 0
  end

  test "relation choices search hits the server and limits results" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, = publish_customers_orders(project)
      klass = Organizations::Model::Entry.for(customers)
      first = klass.create!
      klass.create!
      { first: first.id }
    end

    get tenant_record_relation_choices_url(project, "orders", host: tenant_host,
      attribute: "customer", mode: "pick", q: ids[:first].to_s)
    assert_response :success
    assert_select "[role=option]", text: /Customer #{ids[:first]}/
    assert_select "[role=option]", text: /Customer/, count: 1

    get tenant_record_relation_choices_url(project, "orders", host: tenant_host,
      attribute: "customer", mode: "pick", "exclude_ids[]": ids[:first])
    assert_response :success
    assert_select "[role=option]", text: /Customer #{ids[:first]}/, count: 0
  end

  test "attaches a png on create and shows the file" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_assets(project) }

    get new_tenant_record_url(project, "assets", host: tenant_host)
    assert_select "input[type=file][name='record[photo]']"

    post tenant_records_url(project, "assets", host: tenant_host),
      params: { record: { photo: uploaded_file("photo.png", "image/png", mini_png) } }
    record = Tenancy::Record.with_tenant("acme") { assets_class(project).last }
    assert_redirected_to tenant_record_url(project, "assets", record, host: tenant_host)
    Tenancy::Record.with_tenant("acme") do
      assert record.reload.photo.attached?
      assert record.photo.blob.key.start_with?("acme/")
    end

    get tenant_record_url(project, "assets", record, host: tenant_host, tab: "files")
    assert_select "dd a[data-turbo=false]", text: "photo.png"
  end

  test "rejects a disallowed file type" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_assets(project) }

    post tenant_records_url(project, "assets", host: tenant_host),
      params: { record: { photo: uploaded_file("note.txt", "text/plain", "hello") } }

    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") { assert_equal 0, assets_class(project).count }
  end

  test "rejects a blank required title" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }

    post tenant_records_url(project, "notes", host: tenant_host),
      params: { record: { title: "", status: "open" } }

    assert_response :unprocessable_entity
    Tenancy::Record.with_tenant("acme") { assert_equal 0, notes_class(project).count }
  end

  test "serves a published model while its republish is running or failed" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      Organizations::Model::Entry.for(model).create!(title: "keeps the table non-empty")
      extra = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
      assert model.publish_later
      extra.update_columns(required: true)
      model.apply_publication!
      assert model.reload.publication_error?
    end

    get tenant_records_url(project, "notes", host: tenant_host)
    assert_response :success
    get tenant_project_url(project, host: tenant_host)
    assert_response :success
    assert_select "a[href=?]", tenant_records_path(project, "notes")
  end

  test "the new form is pre-filled with the defaults, create fills omitted fields, edit and update never reapply them" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_backlog(project) }

    get new_tenant_record_url(project, "backlog", host: tenant_host)
    assert_response :success
    assert_select "input[name='record[priority]'][value='3']"
    assert_select "select[name='record[status]'] option[selected][value=open]"
    assert_select "input[type=checkbox][name='record[urgent]'][checked]"
    assert_select "input[name='record[title]']:not([value])"

    post tenant_records_url(project, "backlog", host: tenant_host), params: { record: { title: "Only title" } }
    assert_response :redirect
    row = Tenancy::Record.with_tenant("acme") { backlog_class(project).sole }
    assert_equal [ 3, "open", true ], [ row.priority, row.status, row.urgent ]

    post tenant_records_url(project, "backlog", host: tenant_host), params: { record: { title: "Explicit", priority: "9", status: "closed", urgent: "0" } }
    explicit = Tenancy::Record.with_tenant("acme") { backlog_class(project).find_by!(title: "Explicit") }
    assert_equal [ 9, "closed", false ], [ explicit.priority, explicit.status, explicit.urgent ]

    Tenancy::Record.with_tenant("acme") { row.update_columns(priority: nil, status: nil) }
    get edit_tenant_record_url(project, "backlog", row.id, host: tenant_host)
    assert_select "input[type=hidden][name='record[priority]'][value='']"
    assert_select "select[name='record[status]'] option[selected]", count: 0
    patch tenant_record_url(project, "backlog", row.id, host: tenant_host), params: { record: { title: "Renamed" } }
    Tenancy::Record.with_tenant("acme") do
      row.reload
      assert_equal "Renamed", row.title
      assert_nil row.priority
      assert_nil row.status
    end
  end

  test "the panel opens a record beside the grid and keeps the query of the list" do
    sign_in_tenant
    project = seeded_project
    record = Tenancy::Record.with_tenant("acme") do
      publish_backlog(project)
      backlog_class(project).create!(title: "Ship", priority: 1, status: "closed", urgent: false)
    end

    get tenant_records_url(project, "backlog", host: tenant_host, sort: "title", record: record.id)
    assert_response :success
    assert_select "table"
    assert_select "tr[data-record-id='#{record.id}'][aria-current=true]"
    assert_select "turbo-frame#record_panel section[aria-labelledby=record-panel-title]" do
      assert_select "p", text: "Backlog ##{record.id}"
      assert_select "h2#record-panel-title", text: "Ship"
      assert_select "a[href=?][data-turbo-frame=_top].bg-transparent", tenant_record_path(project, "backlog", record, sort: "title"), text: "Open"
      assert_select "a[href=?][aria-label='Close panel'][data-turbo-frame=record_panel][data-turbo-action=advance]",
        tenant_records_path(project, "backlog", sort: "title")
      assert_select "a[href=?]", tenant_records_path(project, "backlog", sort: "title", record: record.id, edit: 1), text: "Edit"
      assert_select "button", text: "Delete"
      assert_select "dt", text: "Status"
      assert_select "dd", text: "closed"
      assert_select "dd", text: "Ship"
      assert_select "a", text: "Related", count: 0
    end

    get tenant_records_url(project, "backlog", host: tenant_host, record: record.id, edit: 1)
    assert_select "turbo-frame#record_panel form[action=?][data-turbo-frame=_top][data-turbo-action=replace]", tenant_record_path(project, "backlog", record) do
      assert_select "input[name=surface][value=panel]"
      assert_select "input[name='record[title]'][value=Ship]"
      assert_select "legend", text: "Fields"
      assert_select "a[href=?]", tenant_records_path(project, "backlog", record: record.id), text: "Cancel"
    end

    get tenant_records_url(project, "backlog", host: tenant_host)
    assert_select "turbo-frame#record_panel:empty"
    assert_select "tr[aria-current]", 0
  end

  test "the panel says not found for a missing record or one outside own, without its values" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(model)
      hidden = Organizations::Model::Entry.for(model).create!(title: "Secret", status: "open", owned_by_id: owner.id)
      { hidden: hidden.id, member: member.email }
    end

    get tenant_records_url(project, "notes", host: tenant_host, record: 999_999)
    assert_response :success
    assert_select "turbo-frame#record_panel h2", text: "Record not found"

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }
    get tenant_records_url(project, "notes", host: tenant_host, record: ids[:hidden])
    assert_response :success
    assert_select "turbo-frame#record_panel h2", text: "Record not found"
    assert_no_match "Secret", response.body
  end

  test "the new form opens in the panel with the defaults and creates from it" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_backlog(project) }

    get tenant_records_url(project, "backlog", host: tenant_host, sort: "title", record: "new")
    assert_select "turbo-frame#record_panel header p", text: "New Backlog"
    assert_select "turbo-frame#record_panel form[action=?][method=post]", tenant_records_path(project, "backlog", sort: "title") do
      assert_select "input[name='record[title]'][autofocus]"
      assert_select "input[type=hidden][name='record[priority]'][value='3']"
      assert_select "select[name='record[status]'] option[selected][value=open]"
      assert_select "input[type=checkbox][name='record[urgent]'][checked]"
      assert_select "input[name=continue][value='']"
      assert_select "kbd", text: "⌘"
    end

    post tenant_records_url(project, "backlog", host: tenant_host, sort: "title"),
      params: { surface: "panel", record: { title: "First" } }
    first = Tenancy::Record.with_tenant("acme") { backlog_class(project).find_by!(title: "First") }
    assert_redirected_to tenant_records_url(project, "backlog", host: tenant_host, sort: "title", record: first.id)

    post tenant_records_url(project, "backlog", host: tenant_host),
      params: { surface: "panel", continue: "1", record: { title: "Second" } }
    assert_redirected_to tenant_records_url(project, "backlog", host: tenant_host, record: "new")
    assert_equal 2, Tenancy::Record.with_tenant("acme") { backlog_class(project).count }
  end

  test "a panel form that does not save answers 422 with the error beside the field" do
    sign_in_tenant
    project = seeded_project
    note = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      notes_class(project).create!(title: "Taken", status: "open")
    end

    post tenant_records_url(project, "notes", host: tenant_host, q: "ta"),
      params: { surface: "panel", record: { title: "", amount: "7" } }
    assert_response :unprocessable_entity
    assert_select "table"
    assert_select "turbo-frame#record_panel form[action=?]", tenant_records_path(project, "notes", q: "ta") do
      assert_select "label", text: /Title/ do
        assert_select "span[aria-hidden=true]", text: "*"
      end
      assert_select "input[name='record[title]'][aria-invalid=true][aria-required=true][aria-describedby=record_title-error]"
      assert_select "p#record_title-error", text: "can't be blank"
      assert_select "input[type=hidden][name='record[amount]'][value='7']"
    end
    assert_equal 1, Tenancy::Record.with_tenant("acme") { notes_class(project).count }

    patch tenant_record_url(project, "notes", note, host: tenant_host),
      params: { surface: "panel", record: { title: "Taken", amount: "1" } }
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, record: note.id)

    other = Tenancy::Record.with_tenant("acme") { notes_class(project).create!(title: "Other", status: "open") }
    patch tenant_record_url(project, "notes", other, host: tenant_host),
      params: { surface: "panel", record: { title: "Taken" } }
    assert_response :unprocessable_entity
    assert_select "turbo-frame#record_panel input[name='record[title]'][aria-invalid=true][value=Taken]"
    assert_select "turbo-frame#record_panel p#record_title-error"
    assert_equal "Other", Tenancy::Record.with_tenant("acme") { other.reload.title }
  end

  test "the panel hides what the role cannot do and the server still refuses it" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      member = own_reader(model, action: "read", scope: "all")
      note = Organizations::Model::Entry.for(model).create!(title: "Read me", status: "open")
      { note: note.id, member: member.email }
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }

    get tenant_records_url(project, "notes", host: tenant_host, record: ids[:note], edit: 1)
    assert_response :success
    assert_select "turbo-frame#record_panel h2", text: "Read me"
    assert_select "turbo-frame#record_panel form", 0
    assert_select "a", text: "Edit", count: 0
    assert_select "button", text: "Delete", count: 0
    assert_select "a", text: "New record", count: 0

    get tenant_records_url(project, "notes", host: tenant_host, record: "new")
    assert_select "turbo-frame#record_panel:empty"

    patch tenant_record_url(project, "notes", ids[:note], host: tenant_host), params: { surface: "panel", record: { title: "Changed" } }
    assert_response :forbidden
    delete tenant_record_url(project, "notes", ids[:note], host: tenant_host), params: { surface: "panel" }
    assert_response :forbidden
    assert_equal "Read me", Tenancy::Record.with_tenant("acme") { notes_class(project).find(ids[:note]).title }
  end

  test "deleting from the panel goes back to the same list without the record" do
    sign_in_tenant
    project = seeded_project
    note = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      notes_class(project).create!(title: "Gone", status: "open")
    end

    get tenant_records_url(project, "notes", host: tenant_host, record: note.id)
    assert_select "turbo-frame#record_panel dialog", 0
    assert_select "turbo-frame#record_panel form[action=?][data-turbo-frame=_top]", tenant_record_path(project, "notes", note) do
      assert_select "input[name=_method][value=delete]"
      assert_select "input[name=surface][value=panel]"
    end

    delete tenant_record_url(project, "notes", note, host: tenant_host, sort: "title"), params: { surface: "panel" }
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, sort: "title")
    assert_equal 0, Tenancy::Record.with_tenant("acme") { notes_class(project).count }
    assert_equal 1, Tenancy::Record.with_tenant("acme") { notes_class(project).discarded.count }
  end

  test "an N:N combobox adds and removes only what changed and keeps links the form did not show" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      doctors, patients, junction = publish_doctors_patients(project)
      doctor = Organizations::Model::Entry.for(doctors).create!
      shown, added, unseen = 3.times.map { Organizations::Model::Entry.for(patients).create! }
      doctors_class = Organizations::Model::Entry.for(doctors)
      assert doctor.persist_payload({ patients_add_ids: [ shown.id, unseen.id ] }, actor: Organizations::User.order(:id).first, create: false)
      { doctor: doctor.id, shown: shown.id, added: added.id, unseen: unseen.id, junction: junction.identifier, doctors_class: }
    end

    get tenant_records_url(project, "doctors", host: tenant_host, record: ids[:doctor], edit: 1)
    assert_select "turbo-frame#record_panel" do
      assert_select "legend", text: "Relations"
      assert_select "input[type=hidden][name='record_links[patients][]'][value='#{ids[:shown]}']"
      assert_select "input[type=hidden][name='record_links_shown[patients][]'][value='#{ids[:shown]}']"
    end

    patch tenant_record_url(project, "doctors", ids[:doctor], host: tenant_host), params: {
      surface: "panel",
      record_links: { patients: [ "", ids[:added].to_s ] },
      record_links_shown: { patients: [ ids[:shown].to_s ] }
    }
    assert_redirected_to tenant_records_url(project, "doctors", host: tenant_host, record: ids[:doctor])
    linked = Tenancy::Record.with_tenant("acme") do
      ids[:doctors_class].find(ids[:doctor]).linked_ids(ids[:doctors_class].link_rules.first)
    end
    assert_equal [ ids[:added], ids[:unseen] ].sort, linked.sort

    get tenant_records_url(project, "doctors", host: tenant_host, record: ids[:doctor])
    assert_select "turbo-frame#record_panel nav a[href*='tab=patients']", text: "Patients"
    assert_select "turbo-frame#record_panel a", text: /Patient #{ids[:added]}/, count: 0

    get tenant_records_url(project, "doctors", host: tenant_host, record: ids[:doctor], tab: "patients")
    assert_select "turbo-frame#record_panel nav a[aria-current=page]", text: "Patients"
    assert_select "turbo-frame#record_panel a", text: /Patient #{ids[:added]}/
  end

  # Orçamento exato (test/test_helpers/query_budget_test_helper.rb): hoje não cresce com os registros. O R1 (#207)
  # tirou as consultas do `Entry.for` por requisição (30 → 22 no índice, 38 → 27 na ficha); a #208 lê as
  # permissões numa consulta só (22 → 19, 27 → 24).
  test "a cell saves one value in place and answers with the cell alone" do
    sign_in_tenant
    project = seeded_project
    note = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      notes_class(project).create!(title: "Draft", status: "open", amount: 1)
    end
    url = tenant_record_url(project, "notes", note, host: tenant_host)

    patch url, params: { surface: "cell", column: "title", record: { title: "Final", amount: "9" } }, as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_select %(turbo-stream[action=replace][targets="td[data-cell='#{note.id}_title']"] template td[data-editor=inline]), 1 do
      assert_select "[data-display]", text: "Final"
      assert_select "template form[action=?]", tenant_record_path(project, "notes", note)
    end
    Tenancy::Record.with_tenant("acme") do
      note.reload
      assert_equal "Final", note.title
      assert_equal 1, note.amount
    end

    patch url, params: { surface: "cell", column: "status", record: { status: "closed" } }, as: :turbo_stream
    assert_select %(turbo-stream[action=replace][targets="td[data-cell='#{note.id}_status']"] [data-display]), text: "closed"
    patch url, params: { surface: "cell", column: "amount", record: { amount: "1240" } }, as: :turbo_stream
    assert_select %(turbo-stream[action=replace][targets="td[data-cell='#{note.id}_amount']"] td.text-right [data-display]), text: "1,240"
    Tenancy::Record.with_tenant("acme") { assert_equal [ "closed", 1240 ], [ note.reload.status, note.amount ] }

    patch url, params: { surface: "cell", column: "id", record: { id: "99" } }, as: :turbo_stream
    assert_response :unprocessable_entity
  end

  test "a cell that does not save answers 422 with the form open and the message" do
    sign_in_tenant
    project = seeded_project
    note = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      notes_class(project).create!(title: "Taken", status: "open")
      notes_class(project).create!(title: "Other", status: "open")
    end
    url = tenant_record_url(project, "notes", note, host: tenant_host)
    cell = "data_grid_cell_#{note.id}_title"
    stream = %(turbo-stream[targets="td[data-cell='#{note.id}_title']"])

    patch url, params: { surface: "cell", column: "title", record: { title: "" } }, as: :turbo_stream
    assert_response :unprocessable_entity
    assert_select "#{stream} td" do
      assert_select "form input[name='record[title]'][aria-invalid=true][aria-describedby=#{cell}_error][value='']"
      assert_select "p##{cell}_error", text: "can't be blank"
      assert_select "template", 0
    end

    patch url, params: { surface: "cell", column: "title", record: { title: "Taken" } }, as: :turbo_stream
    assert_response :unprocessable_entity
    assert_select "#{stream} p##{cell}_error", text: "has already been taken"
    assert_select "#{stream} input[value=Taken]"
    assert_equal "Other", Tenancy::Record.with_tenant("acme") { note.reload.title }
  end

  test "a yes or no cell toggles in place" do
    sign_in_tenant
    project = seeded_project
    item = Tenancy::Record.with_tenant("acme") do
      publish_backlog(project)
      backlog_class(project).create!(title: "Ship", urgent: true)
    end

    patch tenant_record_url(project, "backlog", item, host: tenant_host), params: { surface: "cell", column: "urgent", record: { urgent: "false" } }, as: :turbo_stream
    assert_response :success
    assert_select %(turbo-stream[action=replace][targets="td[data-cell='#{item.id}_urgent']"] td[data-editor=boolean]) do
      assert_select "[data-display][data-toggle]", text: "No"
      assert_select "template[data-label=Yes] input[name='record[urgent]'][value=true]"
    end
    Tenancy::Record.with_tenant("acme") { assert_equal false, item.reload.urgent }
  end

  test "cells edit in place only where the role edits the record, and the server still refuses the rest" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(model)
      klass = Organizations::Model::Entry.for(model)
      theirs = klass.create!(title: "Theirs", status: "open", owned_by_id: owner.id)
      mine = klass.create!(title: "Mine", status: "open", owned_by_id: member.id)
      reader = own_reader(model, email: "reader@example.com", action: "read", scope: "all")
      { theirs: theirs.id, mine: mine.id, member: member.email, reader: reader.email, owner: owner.id }
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }
    get tenant_records_url(project, "notes", host: tenant_host)
    assert_select "tr[data-record-id='#{ids[:mine]}'] td[data-editor=inline]", 3
    assert_select "tr[data-record-id='#{ids[:mine]}'] td[data-editor=panel]", 1
    assert_select "tr[data-record-id='#{ids[:mine]}'] td[data-editor=panel][data-open-url*='edit']", 0
    assert_select "tr[data-record-id='#{ids[:theirs]}']", 0

    patch tenant_record_url(project, "notes", ids[:theirs], host: tenant_host), params: { surface: "cell", column: "title", record: { title: "Hijack" } }, as: :turbo_stream
    assert_response :not_found
    patch tenant_record_url(project, "notes", ids[:mine], host: tenant_host),
      params: { surface: "cell", column: "title", record: { title: "Still mine", owned_by_id: ids[:owner] } }, as: :turbo_stream
    assert_response :success
    Tenancy::Record.with_tenant("acme") do
      mine = notes_class(project).find(ids[:mine])
      assert_equal "Still mine", mine.title
      assert_not_equal ids[:owner], mine.owned_by_id
      assert_equal "Theirs", notes_class(project).find(ids[:theirs]).title
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:reader], password: "password" }
    get tenant_records_url(project, "notes", host: tenant_host)
    assert_select "td[data-editor=inline], td[data-editor=boolean], td template", 0
    assert_select "tr[data-record-id='#{ids[:mine]}'] td[data-editor=panel][data-open-url=?]", tenant_records_path(project, "notes", record: ids[:mine])
    patch tenant_record_url(project, "notes", ids[:mine], host: tenant_host), params: { surface: "cell", column: "title", record: { title: "Nope" } }, as: :turbo_stream
    assert_response :forbidden
  end

  test "the grid offers a box per row and the bulk bar by permission" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      note = notes_class(project).create!(title: "One", status: "open")
      reader = own_reader(model, email: "reader@example.com", action: "read", scope: "all")
      { note: note.id, reader: reader.email }
    end
    bulk = bulk_tenant_records_path(project, "notes", sort: "title")

    get tenant_records_url(project, "notes", host: tenant_host, sort: "title")
    assert_select "[data-controller=bulk-selection]" do
      assert_select "tr[data-record-id='#{ids[:note]}'] td[data-editor=select] input[type=checkbox][value='#{ids[:note]}'][aria-label=?]", "Select record #{ids[:note]}"
      assert_select "[role=toolbar][aria-label='Bulk actions']" do
        assert_select "button", text: "Edit field"
        assert_select "form[action=?] input[name=_method][value=delete]", bulk
        assert_select "button", text: "Delete"
      end
      assert_select "form#bulk_edit_form[action=?]", bulk do
        assert_select "select[name=column] option", 3
        assert_select "fieldset[data-column=title]:not([disabled]) input[name='record[title]']"
        assert_select "fieldset[data-column=status][disabled] select[name='record[status]']"
        assert_select "fieldset[data-column=amount][disabled] input[name='record[amount]']"
      end
    end

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:reader], password: "password" }
    get tenant_records_url(project, "notes", host: tenant_host)
    assert_select "td[data-editor=select], [data-controller=bulk-selection], [role=toolbar]", 0
  end

  test "bulk edit gives the selected records one value, all or none" do
    sign_in_tenant
    project = seeded_project
    notes = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      %w[ A B C ].map { |title| notes_class(project).create!(title:, status: "open") }
    end
    url = bulk_tenant_records_url(project, "notes", host: tenant_host, sort: "title")

    patch url, params: { ids: notes.first(2).map(&:id), column: "status", record: { status: "closed" }, panel: notes.third.id }
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, sort: "title", record: notes.third.id)
    assert_equal "2 records updated", flash[:notice]
    Tenancy::Record.with_tenant("acme") { assert_equal %w[ closed closed open ], notes.map { |note| note.reload.status } }

    patch url, params: { ids: notes.map(&:id), column: "title", record: { title: "Same" } }, as: :turbo_stream
    assert_response :unprocessable_entity
    assert_select "turbo-stream[action=update][target=bulk_edit_error] template", text: /\ANothing changed\. ##{notes.second.id}: Title has already been taken\z/
    Tenancy::Record.with_tenant("acme") { assert_equal %w[ A B C ], notes.map { |note| note.reload.title } }

    patch url, params: { ids: [ notes.first.id ], column: "id", record: { id: "99" } }
    assert_response :unprocessable_entity
    patch url, params: { ids: [], column: "status", record: { status: "open" } }
    assert_response :unprocessable_entity
    patch url, params: { ids: (1..21).to_a, column: "status", record: { status: "open" } }
    assert_response :unprocessable_entity
  end

  test "bulk delete sends the selected records to the trash and Undo brings them all back" do
    sign_in_tenant
    project = seeded_project
    notes = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      %w[ A B C ].map { |title| notes_class(project).create!(title:, status: "open") }
    end
    ids = notes.first(2).map(&:id)

    get tenant_records_url(project, "notes", host: tenant_host, sort: "title", record: ids.first)
    assert_select "form[action=?] input[name=_method][value=delete]", bulk_tenant_records_path(project, "notes", sort: "title", panel: ids.first)
    delete bulk_tenant_records_url(project, "notes", host: tenant_host, sort: "title", panel: ids.first), params: { ids: }
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, sort: "title")
    restore_path = restore_bulk_tenant_records_path(project, "notes", ids:, sort: "title")
    assert_equal({ "message" => "2 records deleted", "href" => restore_path }, flash[:undo])
    follow_redirect!
    assert_equal %w[ C ], grid_titles
    Tenancy::Record.with_tenant("acme") { assert_equal ids.sort, notes_class(project).discarded.pluck(:id).sort }

    post restore_path
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, sort: "title")
    assert_equal "2 records restored", flash[:notice]
    Tenancy::Record.with_tenant("acme") { assert_equal 3, notes_class(project).count }

    post restore_path
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host, sort: "title")
    assert_match(/not found/, flash[:alert])
  end

  test "bulk delete and its Undo follow the relations between the selected records" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      items = project.models.create!(name: "Item", identifier: "items")
      items.model_attributes.create!(name: "Name", identifier: "name", kind: "text")
      items.model_attributes.create!(name: "Parent", identifier: "parent", kind: "relation", cardinality: "n_to_one", related_model: items)
      klass = Organizations::Model::Entry.for(publish_model(items))
      # middle → top, bottom → middle: the one pointing has the lower id on one link and the higher on the other.
      middle = klass.create!(name: "middle")
      top = klass.create!(name: "top")
      middle.update!(parent_id: top.id)
      bottom = klass.create!(name: "bottom", parent_id: middle.id)
      [ middle.id, top.id, bottom.id ]
    end
    items = -> { Organizations::Model::Entry.for(project.models.find_by!(identifier: "items")) }

    delete bulk_tenant_records_url(project, "items", host: tenant_host), params: { ids: }
    assert_equal "3 records deleted", flash[:undo]["message"]
    Tenancy::Record.with_tenant("acme") { assert_equal ids.sort, items.call.discarded.pluck(:id).sort }

    post flash[:undo]["href"]
    assert_equal "3 records restored", flash[:notice]
    Tenancy::Record.with_tenant("acme") do
      assert_empty items.call.discarded
      assert_equal [ ids[1], ids[0] ], items.call.where(id: [ ids[0], ids[2] ]).order(:id).pluck(:parent_id)
    end

    delete bulk_tenant_records_url(project, "items", host: tenant_host), params: { ids: ids.first(2) }
    assert_match(/\ANothing changed\. ##{ids[0]}: /, flash[:alert])
    Tenancy::Record.with_tenant("acme") { assert_empty items.call.discarded }
  end

  test "bulk delete refuses them all when one is still pointed at" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      customers, orders = publish_customers_orders(project)
      free = Organizations::Model::Entry.for(customers).create!
      held = Organizations::Model::Entry.for(customers).create!
      Organizations::Model::Entry.for(orders).create!(customer_id: held.id)
      [ free.id, held.id ]
    end

    delete bulk_tenant_records_url(project, "customers", host: tenant_host), params: { ids: }
    assert_redirected_to tenant_records_url(project, "customers", host: tenant_host)
    assert_match(/\ANothing changed\./, flash[:alert])
    assert_nil flash[:undo]
    Tenancy::Record.with_tenant("acme") { assert_equal 2, Organizations::Model::Entry.for(project.models.find_by!(identifier: "customers")).where(id: ids).count }
  end

  test "a bulk action never widens own and asks for the action's permission" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      owner = Organizations::User.order(:id).first
      member = own_reader(model)
      klass = Organizations::Model::Entry.for(model)
      theirs = klass.create!(title: "Theirs", status: "open", owned_by_id: owner.id)
      mine = klass.create!(title: "Mine", status: "open", owned_by_id: member.id)
      reader = own_reader(model, email: "reader@example.com", action: "read", scope: "all")
      { theirs: theirs.id, mine: mine.id, member: member.email, reader: reader.email }
    end
    url = bulk_tenant_records_url(project, "notes", host: tenant_host)
    both = [ ids[:mine], ids[:theirs] ]

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }
    patch url, params: { ids: both, column: "status", record: { status: "closed" } }
    assert_redirected_to tenant_records_url(project, "notes", host: tenant_host)
    assert_match(/not found/, flash[:alert])
    delete url, params: { ids: both }
    assert_match(/not found/, flash[:alert])
    Tenancy::Record.with_tenant("acme") do
      assert_equal %w[ open open ], notes_class(project).where(id: both).pluck(:status)
      assert_empty notes_class(project).discarded
    end
    delete url, params: { ids: [ ids[:mine] ] }
    assert flash[:undo]

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:reader], password: "password" }
    patch url, params: { ids: [ ids[:theirs] ], column: "status", record: { status: "closed" } }
    assert_response :forbidden
    delete url, params: { ids: [ ids[:theirs] ] }
    assert_response :forbidden
    post restore_bulk_tenant_records_url(project, "notes", host: tenant_host), params: { ids: [ ids[:mine] ] }
    assert_response :forbidden
  end

  test "index query budget does not grow with the records" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      publish_budget_models(project)
      seed_budget_doctors(project, 10)
    end

    # One of the 21 is the presence stack in the header, one query whatever the records.
    assert_queries_count(21) { get tenant_records_url(project, "budget_doctors", host: tenant_host) }
    assert_response :success

    Tenancy::Record.with_tenant("acme") { seed_budget_doctors(project, 10) }
    assert_queries_count(21) { get tenant_records_url(project, "budget_doctors", host: tenant_host) }
    assert_response :success
  end

  test "show query budget" do
    sign_in_tenant
    project = seeded_project
    doctor_id = Tenancy::Record.with_tenant("acme") do
      publish_budget_models(project)
      seed_budget_doctors(project, 10).first
    end

    assert_queries_count(27) { get tenant_record_url(project, "budget_doctors", doctor_id, host: tenant_host) }
    assert_response :success
  end

  test "the grid listens to its model's refresh stream and shows its group mates in the header" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      notes = publish_notes(project)
      present(colleague("Ana"), notes)
    end

    get tenant_records_url(project, "notes", host: tenant_host)
    assert_response :success
    assert_select "turbo-cable-stream-source[signed-stream-name]", count: 1
    assert_select "header turbo-frame#records_presence[data-controller=records-presence] [role=group][aria-label='Also in this table']" do
      assert_select "[role=img][aria-label='Ana Silva']", count: 1
    end
    assert_select "header *", text: /\A(Live|Ao vivo)\z/, count: 0
  end

  test "presence shows two group mates and +N for the rest, never the viewer nor someone outside the groups" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") do
      notes = publish_notes(project)
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      present(owner, notes)
      %w[ Ana Bia Caio Duda ].each { |name| present(colleague(name), notes) }
      outsider = own_reader(notes, email: "outsider@example.com", action: "read")
      present(outsider, notes)
    end

    get tenant_record_presence_url(project, "notes", host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#records_presence [role=group]" do
      assert_select "[role=img][aria-label]", count: 3
      assert_select "[aria-label='Ana Silva']", count: 1
      assert_select "[aria-label='Bia Silva']", count: 1
      assert_select "[aria-label='2 more']", text: "+2", count: 1
    end
    assert_select "[aria-label='Mem Ber']", count: 0
  end

  test "presence renders an empty frame alone, and is refused without read on the model" do
    sign_in_tenant
    project = seeded_project
    Tenancy::Record.with_tenant("acme") { publish_notes(project) }

    get tenant_record_presence_url(project, "notes", host: tenant_host)
    assert_response :success
    assert_select "turbo-frame#records_presence", count: 1
    assert_select "turbo-frame#records_presence *", count: 0

    sign_out
    reader = Tenancy::Record.with_tenant("acme") do
      publish_model(project.models.create!(name: "Task", identifier: "tasks"))
      own_reader(project.models.find_by!(identifier: "tasks"), action: "read")
    end
    use_session_cookie(Tenancy::Record.with_tenant("acme") { reader.sessions.create! })
    get tenant_record_presence_url(project, "notes", host: tenant_host)
    assert_response :forbidden
  end

  test "every write from the screen signals one refresh to the model's grid" do
    sign_in_tenant
    project = seeded_project
    notes = Tenancy::Record.with_tenant("acme") { publish_notes(project) }
    stream = Tenancy::Record.with_tenant("acme") { Organizations::Model.stream_name(notes.id, :records) }

    assert_turbo_stream_broadcasts(stream, count: 1) do
      perform_enqueued_jobs { post tenant_records_url(project, "notes", host: tenant_host), params: { record: { title: "Hello" } } }
    end
    id = Tenancy::Record.with_tenant("acme") { notes_class(project).last.id }
    url = tenant_record_url(project, "notes", id, host: tenant_host)
    assert_turbo_stream_broadcasts(stream, count: 1) do
      perform_enqueued_jobs { patch url, params: { record: { title: "Edited" } } }
    end
    assert_turbo_stream_broadcasts(stream, count: 1) do
      perform_enqueued_jobs { patch url, params: { surface: "cell", column: "title", record: { title: "Cell" } }, as: :turbo_stream }
    end
    assert_turbo_stream_broadcasts(stream, count: 1) { perform_enqueued_jobs { delete url } }
    assert_turbo_stream_broadcasts(stream, count: 1) do
      perform_enqueued_jobs { post restore_tenant_record_url(project, "notes", id, host: tenant_host) }
    end
  end

  test "form, panel, cell, trash and restore record the history with the actor; a write that changes nothing records none" do
    sign_in_tenant
    project = seeded_project
    owner_id = Tenancy::Record.with_tenant("acme") do
      publish_notes(project).model_attributes.find_by!(identifier: "status").update!(history_values: true)
      Organizations::User.find_by!(email: platform_users(:one).email).id
    end

    post tenant_records_url(project, "notes", host: tenant_host), params: { record: { title: "A", status: "open", amount: "" } }
    post tenant_records_url(project, "notes", host: tenant_host), params: { surface: "panel", record: { title: "B", status: "", amount: "" } }
    note = Tenancy::Record.with_tenant("acme") { notes_class(project).find_by!(title: "A") }
    url = tenant_record_url(project, "notes", note, host: tenant_host)
    patch url, params: { record: { title: "A2", status: "closed", amount: "" } }
    patch url, params: { record: { title: "A2", status: "closed", amount: "" } }
    patch url, params: { surface: "cell", column: "title", record: { title: "A3" } }, as: :turbo_stream
    patch url, params: { surface: "cell", column: "title", record: { title: "A3" } }, as: :turbo_stream
    delete url
    post restore_tenant_record_url(project, "notes", note, host: tenant_host)

    events = record_events
    assert_equal [
      [ "record.created", { "changed" => %w[ title status ], "values" => { "status" => [ nil, "open" ] } } ],
      [ "record.created", { "changed" => %w[ title ] } ],
      [ "record.updated", { "changed" => %w[ title status ], "values" => { "status" => %w[ open closed ] } } ],
      [ "record.updated", { "changed" => %w[ title ] } ],
      [ "record.discarded", { "state" => %w[ active discarded ] } ],
      [ "record.restored", { "state" => %w[ discarded active ] } ]
    ], events.map { |event| [ event.action, event.diff ] }
    assert(events.all? { |event| [ event.source, event.actor_id, event.actor_label ] == [ "web", owner_id, nil ] })
    assert_equal [ note.id ] * 4, events.values_at(0, 2, 3, 4).map(&:auditable_id)
  end

  test "a bulk action records one event per record under one request id, and a refused batch records none" do
    sign_in_tenant
    project = seeded_project
    notes, held = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      customers, orders = publish_customers_orders(project)
      held = Organizations::Model::Entry.for(customers).create!
      Organizations::Model::Entry.for(orders).create!(customer_id: held.id)
      [ %w[ A B C ].map { |title| notes_class(project).create!(title:, status: "open") }, [ Organizations::Model::Entry.for(customers).create!.id, held.id ] ]
    end
    ids = notes.map(&:id)

    patch bulk_tenant_records_url(project, "notes", host: tenant_host), params: { ids:, column: "status", record: { status: "closed" } }
    delete bulk_tenant_records_url(project, "notes", host: tenant_host), params: { ids: }
    post restore_bulk_tenant_records_url(project, "notes", host: tenant_host), params: { ids: }
    events = record_events
    assert_equal %w[ record.updated record.discarded record.restored ].flat_map { |action| [ action ] * 3 }, events.map(&:action)
    events.each_slice(3) do |batch|
      assert_equal ids.sort, batch.map(&:auditable_id).sort
      assert_equal 1, batch.map(&:request_id).uniq.size
    end
    assert_equal 3, events.map(&:request_id).uniq.size

    patch bulk_tenant_records_url(project, "notes", host: tenant_host), params: { ids:, column: "title", record: { title: "Same" } }, as: :turbo_stream
    assert_response :unprocessable_entity
    delete bulk_tenant_records_url(project, "customers", host: tenant_host), params: { ids: held }
    assert_match(/\ANothing changed\./, flash[:alert])
    assert_equal events.size, record_events.size
  end

  test "a failing event rolls the whole batch back" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      %w[ A B ].map { |title| notes_class(project).create!(title:, status: "open").id }
    end

    failing_recorder do
      assert_raises(RuntimeError) { patch bulk_tenant_records_url(project, "notes", host: tenant_host), params: { ids:, column: "status", record: { status: "closed" } } }
      assert_raises(RuntimeError) { delete bulk_tenant_records_url(project, "notes", host: tenant_host), params: { ids: } }
    end

    Tenancy::Record.with_tenant("acme") { assert_equal [ %w[ A open ], %w[ B open ] ], notes_class(project).order(:title).pluck(:title, :status) }
    assert_empty record_events
  end

  test "a bulk trash and restore of junction rows records one event per end under one request; a failing end event rolls the batch back" do
    sign_in_tenant
    project = seeded_project
    doctors, ids = Tenancy::Record.with_tenant("acme") do
      doctors, patients, junction = publish_doctors_patients(project)
      junction.model_attributes.create!(name: "Since", identifier: "since", kind: "text")
      publish_model(junction.reload)
      doctor_class = Organizations::Model::Entry.for(doctors)
      this_col, other_col = doctor_class.junction_columns(doctor_class.link_rules.first)
      doctor = doctor_class.create!
      patient_ids = 2.times.map { Organizations::Model::Entry.for(patients).create!.id }
      rows = patient_ids.map { |patient_id| Organizations::Model::Entry.for(junction.reload).create!(this_col => doctor.id, other_col => patient_id) }
      [ doctors, { doctor: doctor.id, patients: patient_ids, rows: rows.map(&:id), junction: junction.identifier } ]
    end
    trash = -> { delete bulk_tenant_records_url(project, ids[:junction], host: tenant_host), params: { ids: ids[:rows] } }

    failing_recorder(doctors) { assert_raises(RuntimeError) { trash.call } }
    Tenancy::Record.with_tenant("acme") { assert_equal 2, Organizations::Model::Entry.for(project.models.find_by!(identifier: ids[:junction])).count }
    assert_empty record_events

    trash.call
    post restore_bulk_tenant_records_url(project, ids[:junction], host: tenant_host), params: { ids: ids[:rows] }

    events = record_events
    assert_equal [ ids[:doctor], *ids[:patients] ] * 2, events.map(&:auditable_id)
    assert_equal [ %w[ discarded discarded ], %w[ restored restored ] ], events.values_at(0, 3).map { |event| event.diff["links"].map { |link| link["change"] } }
    assert_equal [ ids[:patients] ] * 2, events.values_at(0, 3).map { |event| event.diff["links"].map { |link| link["target_id"] } }
    events.each_slice(3) { |batch| assert_equal 1, batch.map(&:request_id).uniq.size }
    assert_equal 2, events.map(&:request_id).uniq.size
  end

  test "a refused write records no event: forbidden, outside own, invalid, still pointed at, dangling" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      customers, orders = publish_customers_orders(project)
      held = Organizations::Model::Entry.for(customers).create!
      Organizations::Model::Entry.for(orders).create!(customer_id: held.id)
      gone = Organizations::Model::Entry.for(customers).create!
      order = Organizations::Model::Entry.for(orders).create!(customer_id: gone.id)
      assert order.discard
      assert gone.discard
      member = own_reader(model)
      reader = own_reader(customers, email: "reader@example.com", action: "read", scope: "all")
      theirs = notes_class(project).create!(title: "Theirs", owned_by_id: Organizations::User.order(:id).first.id)
      { held: held.id, order: order.id, theirs: theirs.id, member: member.email, reader: reader.email }
    end
    before = record_events.size

    post tenant_records_url(project, "notes", host: tenant_host), params: { record: { title: "" } }
    assert_response :unprocessable_entity
    delete tenant_record_url(project, "customers", ids[:held], host: tenant_host)
    post restore_tenant_record_url(project, "orders", ids[:order], host: tenant_host)
    assert_match(/deleted record/, flash[:alert].to_s)

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:member], password: "password" }
    patch tenant_record_url(project, "notes", ids[:theirs], host: tenant_host), params: { record: { title: "Mine now" } }
    assert_response :not_found

    delete tenant_logout_url(host: tenant_host)
    post tenant_login_url(host: tenant_host), params: { email: ids[:reader], password: "password" }
    post tenant_records_url(project, "customers", host: tenant_host), params: { record: { name: "x" } }
    assert_response :forbidden

    assert_equal before, record_events.size
  end

  test "history: who reads the trail sees the record's events newest first, by the person's name, values only with the option" do
    sign_in_tenant
    project = seeded_project
    name = Tenancy::Record.with_tenant("acme") do
      publish_notes(project).model_attributes.find_by!(identifier: "status").update!(history_values: true)
      Organizations::User.find_by!(email: platform_users(:one).email).name
    end
    post tenant_records_url(project, "notes", host: tenant_host), params: { record: { title: "A", status: "open", amount: "" } }
    note = Tenancy::Record.with_tenant("acme") { notes_class(project).find_by!(title: "A") }
    url = tenant_record_url(project, "notes", note, host: tenant_host)
    patch url, params: { record: { title: "A2", status: "closed", amount: "" } }

    # No relations: History is the only tab, and the one shown.
    get url
    assert_response :success
    assert_select "turbo-frame#record_page_relations nav a", count: 1
    assert_select "turbo-frame#record_page_relations nav a[aria-current=page][href=?]", tenant_record_path(project, "notes", note, tab: "history"), text: /\AHistory/
    assert_equal [ "#{name} edited 2 fields", "#{name} created the record" ],
      css_select("[data-history-timeline=full] [data-sentence]").map { |sentence| sentence.text.squish }
    assert_equal [ "Title Changed, value not kept", "Status open → to closed", "Status open", "Title Filled in, value not kept" ],
      css_select("[data-history-changes] > div").map { |line| line.text.squish }
    assert_select "[data-history-timeline] [data-source]", text: "Web", count: 2
    assert_select "[data-history-timeline]", text: /System/, count: 0
    assert_select "turbo-frame#record_page_relations nav a[aria-current=page] span", text: "2"
    assert_select "a[data-turbo-frame=_top][href=?]", tenant_audit_events_path(project: [ project.id ], model: [ note.class.schema_model_id ], auditable_id: note.id), text: "View in Activity"

    # The panel: History is its last tab; the trail is read only on it, the 5 latest, then the page.
    panel = tenant_records_url(project, "notes", host: tenant_host, record: note.id)
    unread_history { get panel }
    assert_response :success
    assert_equal "History", css_select("turbo-frame#record_panel nav a").map { |tab| tab.text.squish }.last
    assert_select "[data-history-timeline]", count: 0

    Tenancy::Record.with_tenant("acme") do
      Current.source = "web"
      admin = Organizations::User.find_by!(email: platform_users(:one).email)
      4.times { |index| assert note.persist_payload({ "amount" => (index + 1).to_s }, actor: admin, create: false) }
    ensure
      Current.reset
    end
    get panel, params: { tab: "history" }
    assert_select "turbo-frame#record_panel nav a[aria-current=page]", text: "History"
    assert_select "[data-history-timeline=summary] li[data-event-id]", count: 5
    assert_select "[data-history-timeline=summary] li[data-event-id]", text: /created the record/, count: 0
    assert_select "a[data-turbo-frame=_top][href=?]", tenant_record_path(project, "notes", note, tab: "history"), text: "View full history"
  end

  test "history: without audit:read no tab, no link in the panel and no read of the trail" do
    project = seeded_project
    note = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project)
      own_reader(model, action: "read", scope: "all")
      notes_class(project).create!(title: "A", status: "open")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    unread_history do
      get tenant_record_url(project, "notes", note, host: tenant_host, tab: "history")
      assert_response :success
      assert_select "h1", text: "A"
      assert_select "turbo-frame#record_page_relations", count: 0
      assert_select "a", text: "History", count: 0

      get tenant_records_url(project, "notes", host: tenant_host, record: note.id, tab: "history")
      assert_response :success
      assert_select "a", text: "History", count: 0
      assert_select "[data-history-timeline]", count: 0
      assert_select "nav a[aria-current=page]", text: "Fields"
    end
  end

  test "history: another tab does not read the trail; History is the last tab and opens with ?tab=history" do
    sign_in_tenant
    project = seeded_project
    customer = Tenancy::Record.with_tenant("acme") do
      customers, = publish_customers_orders(project)
      Organizations::Model::Entry.for(customers).create!
    end
    url = tenant_record_url(project, "customers", customer, host: tenant_host)

    unread_history do
      get url
      assert_response :success
      tabs = css_select("turbo-frame#record_page_relations nav a").map { |tab| tab.text.strip }
      assert_equal "History", tabs.last
      assert_operator tabs.size, :>, 1
      assert_select "nav a[aria-current=page]", text: tabs.first
    end

    get url, params: { tab: "history" }
    assert_select "nav a[aria-current=page]", text: "History"
    assert_select "h2", text: "Nothing in the history yet"
  end

  test "history: own reader sees only the events recorded as owner, without the owner field; who reads all sees its names" do
    sign_in_tenant
    project = seeded_project
    ids = Tenancy::Record.with_tenant("acme") do
      model = publish_notes(project, owned: true)
      member = own_reader(model, action: "read", scope: "own")
      auditor = Organizations::Role.create!(name: "Auditor")
      auditor.permissions.create!(project: "*", resource: "audit", action: "read", scope: "all")
      Organizations::Group.create!(name: "Auditors").tap { |group| group.group_roles.create!(role: auditor) }.memberships.create!(organizations_user: member)
      admin = Organizations::User.find_by!(email: platform_users(:one).email)
      Current.source = "web"
      note = notes_class(project).new
      assert note.persist_payload({ "title" => "Before", "status" => "open" }, actor: admin, create: true)
      note.update_columns(owned_by_id: member.id)
      assert note.persist_payload({ "title" => "After" }, actor: member, create: false)
      Organizations::AuditEvent.where(auditable_id: note.id, action: "record.updated")
        .update_all(diff: { "changed" => %w[ title owned_by ], "values" => { "owned_by" => [ admin.id, member.id ] } })
      theirs = notes_class(project).create!(title: "Theirs", status: "open", owned_by_id: admin.id)
      { note: note.id, theirs: theirs.id, admin: admin.name }
    ensure
      Current.reset
    end
    url = tenant_record_url(project, "notes", ids[:note], host: tenant_host, tab: "history")

    get url
    assert_equal [ "Title Changed, value not kept", "Owner #{ids[:admin].split.map(&:first).join} #{ids[:admin]} → to MB Mem Ber", "Title, Status Filled in, values not kept" ],
      css_select("[data-history-changes] > div").map { |line| line.text.squish }

    sign_out
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    get url
    assert_response :success
    assert_equal [ "Mem Ber edited 1 field" ], css_select("[data-history-timeline] [data-sentence]").map { |sentence| sentence.text.squish }
    assert_equal [ "Title Changed, value not kept" ], css_select("[data-history-changes] > div").map { |line| line.text.squish }

    get tenant_record_url(project, "notes", ids[:theirs], host: tenant_host, tab: "history")
    assert_response :not_found
  end

  test "history: 25 events a page in history_page, keeping the list query, the people in one query" do
    sign_in_tenant
    project = seeded_project
    note = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      admin = Organizations::User.find_by!(email: platform_users(:one).email)
      Current.source = "web"
      note = notes_class(project).new
      assert note.persist_payload({ "title" => "A", "status" => "open" }, actor: admin, create: true)
      note
    ensure
      Current.reset
    end
    url = tenant_record_url(project, "notes", note, host: tenant_host, tab: "history", q: "A")
    single = people_queries { get url }

    Tenancy::Record.with_tenant("acme") do
      admin = Organizations::User.find_by!(email: platform_users(:one).email)
      Current.source = "web"
      25.times { |index| assert note.persist_payload({ "amount" => (index + 1).to_s }, actor: admin, create: false) }
    ensure
      Current.reset
    end

    assert_equal single, people_queries { get url }
    assert_select "[data-history-timeline] li[data-event-id]", count: 25
    next_page = tenant_record_path(project, "notes", note, q: "A", tab: "history", history_page: 2)
    assert_select "nav a[href=?][data-turbo-frame=record_page_relations][data-turbo-action=advance]", next_page, text: "2"

    get tenant_record_url(project, "notes", note, host: tenant_host, tab: "history", q: "A", history_page: 2)
    assert_select "[data-history-timeline] li[data-event-id]", count: 1
    assert_select "[data-history-timeline] li[data-event-id]", text: /created the record/
  end

  test "history: a failed read shows the error in the tab and the rest of the page" do
    sign_in_tenant
    project = seeded_project
    note = Tenancy::Record.with_tenant("acme") do
      publish_notes(project)
      notes_class(project).create!(title: "A", status: "open")
    end

    failing_history_read { get tenant_record_url(project, "notes", note, host: tenant_host, tab: "history") }
    assert_response :success
    assert_select "h1", text: "A"
    assert_select "#record-page-fields", text: "Fields"
    assert_select "turbo-frame#record_page_relations h2", text: "Could not load the history"
    assert_select "turbo-frame#record_page_relations a[href=?]", tenant_record_path(project, "notes", note, tab: "history"), text: "Try again"
  end

  private
  def colleague(first_name)
    owner = Organizations::User.find_by!(email: platform_users(:one).email)
    Organizations::User.create!(first_name:, last_name: "Silva", email: "#{first_name.downcase}@example.com", password: "password",
      skip_default_group: true).tap { |user| user.memberships.create!(group: owner.groups.first) }
  end

  def present(user, model)
    Organizations::Presence.create!(organizations_user: user, model:, token: SecureRandom.uuid, seen_at: Time.current)
  end

  def publish_backlog(project)
    model = project.models.create!(name: "Backlog", identifier: "backlog")
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
    model.model_attributes.create!(name: "Priority", identifier: "priority", kind: "integer", default_value: "3")
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ], default_value: "open")
    model.model_attributes.create!(name: "Urgent", identifier: "urgent", kind: "boolean", default_value: "true")
    assert model.publish_later
    model.apply_publication!
  end

  def backlog_class(project)
    Organizations::Model::Entry.for(project.models.find_by!(identifier: "backlog"))
  end

  def tenant_host = "acme.conectar.localhost"

  def grid_titles = css_select("tbody td[data-cell$=_title]").map { |cell| cell.text.strip }

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: {
      email: platform_users(:one).email,
      password: "password"
    }
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end

  def publish_notes(project, owned: false)
    model = project.models.create!(name: "Note", identifier: "notes", owned:)
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true, unique: true)
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
    model.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def notes_class(project)
    Organizations::Model::Entry.for(project.models.find_by!(identifier: "notes"))
  end

  def assets_class(project)
    Organizations::Model::Entry.for(project.models.find_by!(identifier: "assets"))
  end

  def publish_assets(project, required: false)
    model = project.models.create!(name: "Asset", identifier: "assets")
    model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file", required:)
    publish_model(model)
  end

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end

  def uploaded_file(filename, content_type, bytes)
    path = File.join(Dir.mktmpdir, filename)
    File.binwrite(path, bytes)
    Rack::Test::UploadedFile.new(path, content_type)
  end

  def own_reader(model, email: "member@example.com", user: nil, action: "manage", scope: "own")
    role = Organizations::Role.create!(name: "#{model.name} owner #{SecureRandom.hex(2)}")
    role.permissions.create!(
      project: model.project.identifier,
      resource: model.identifier,
      action:,
      scope:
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

  def orders_class(project)
    Organizations::Model::Entry.for(project.models.find_by!(identifier: "orders"))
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

  def publish_doctors_patients(project, owned_patients: false, owned_doctors: false)
    doctors = project.models.create!(name: "Doctor", identifier: "doctors", owned: owned_doctors)
    patients = project.models.create!(name: "Patient", identifier: "patients", owned: owned_patients)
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

  def record_events
    Tenancy::Record.with_tenant("acme") { Organizations::AuditEvent.where(category: "record").order(:id).to_a }
  end

  # Organizations::RecordHistory must not be built: the trail is not read.
  def unread_history
    Organizations::RecordHistory.singleton_class.alias_method(:original_new, :new)
    Organizations::RecordHistory.define_singleton_method(:new) { |*| raise "the trail was read" }
    yield
  ensure
    Organizations::RecordHistory.singleton_class.alias_method(:new, :original_new)
  end

  def failing_history_read
    original = Organizations::RecordHistory.instance_method(:for_record)
    Organizations::RecordHistory.define_method(:for_record) { |*| raise ActiveRecord::StatementInvalid, "database is locked" }
    yield
  ensure
    Organizations::RecordHistory.define_method(:for_record, original)
  end

  def people_queries
    count = 0
    counter = ->(*, payload) { count += 1 if payload[:sql].include?(%(FROM "organizations_users")) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  # Sem modelo, falha todo evento; com modelo, só os dos registros dele.
  def failing_recorder(model = nil)
    original = Audit::Recorder.method(:record)
    Audit::Recorder.define_singleton_method(:record) do |**args|
      raise "audit down" if model.nil? || args[:auditable].class.schema_model_id == model.id

      original.call(**args)
    end
    yield
  ensure
    Audit::Recorder.define_singleton_method(:record, original)
  end
end
