require "application_system_test_case"

class TenantRecordsTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    # Each test has its own file: parallel workers would delete a shared one under each other's upload.
    @photo = Pathname(Dir.mktmpdir).join("system-photo.png")
    File.binwrite(@photo, mini_png)
    publish_notes
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    FileUtils.rm_rf(@photo.dirname)
    destroy_tenant "acme"
    Platform::Organization.delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "creating, editing, deleting and undoing the delete of records in the panel beside the grid" do
    sign_in_tenant
    within("#home-tables") { press "Note" }
    activate "New record"
    assert_current_path(/record=new/)
    within "#record_panel" do
      assert_selector "h2", text: "New record"
      assert_selector "input#record_title:focus"
      fill_labeled "Title", with: "Hello"
      attach_file "Photo", @photo, make_visible: true
      shortcut "Enter", ctrlKey: true
    end
    assert_selector "tbody tr", text: "Hello"
    within "#record_panel" do
      assert_field "Title", with: ""
      assert_selector "input#record_title:focus"
      fill_labeled "Title", with: "World"
      press "Create"
      assert_selector "h2", text: "World"
    end
    assert_selector "tbody tr[aria-current=true]", text: "World"
    assert_current_path(/record=\d+/)

    within("#record_panel") { press "Edit" }
    within "#record_panel" do
      fill_labeled "Title", with: ""
      press "Save"
      assert_selector "p#record_title-error", text: "can't be blank"
      assert_selector "input#record_title[aria-invalid=true]"
      assert_selector "input#record_title:focus"
      fill_labeled "Title", with: "Later"
      press "Save"
      assert_selector "h2", text: "Later"
    end
    assert_selector "tbody tr[aria-current=true]", text: "Later"

    shortcut "ArrowUp"
    within("#record_panel") { assert_selector "h2", text: "Hello" }
    assert_selector "tbody tr[aria-current=true]", text: "Hello"
    within("#record_panel") { assert_text "photo.png" }
    shortcut "ArrowDown"
    within("#record_panel") { assert_selector "h2", text: "Later" }

    within("#record_panel") { press "Delete" }
    assert_no_selector "dialog[open]"
    assert_no_selector "tbody tr", text: "Later"
    assert_selector "#record_panel:empty", visible: :all
    assert_no_current_path(/record=/)
    within("#toasts") { press "Undo" }
    assert_selector "tbody tr[aria-current=true]", text: "Later"
    within("#record_panel") { assert_selector "h2", text: "Later" }
  end

  test "N creates a record and E edits it in the panel, with Ctrl+S saving each form" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") { Organizations::Model.find_by!(identifier: "notes").project }
    visit tenant_records_path(project, "notes")
    assert_selector "a[data-command='New record'][aria-keyshortcuts=N]"

    loading_panel { native_keys "n" }
    within "#record_panel" do
      fill_labeled "Title", with: "Keyboard"
      native_ctrl "s"
      assert_selector "h2", text: "Keyboard", exact_text: true
    end

    record_id = Tenancy::Record.with_tenant("acme") do
      Organizations::Model::Entry.for(project.models.find_by!(identifier: "notes")).find_by!(title: "Keyboard").id
    end
    visit tenant_records_path(project, "notes", record: record_id)
    assert_selector "#record_panel a[data-command=Edit][aria-keyshortcuts=E]"
    native_keys "e"
    within "#record_panel" do
      assert_field "Title", with: "Keyboard"
      fill_labeled "Title", with: "Edited by keyboard"
      native_ctrl "s"
      assert_selector "h2", text: "Edited by keyboard", exact_text: true
    end
    assert_selector "tbody tr", text: "Edited by keyboard"
  end

  test "a record opens in its own page, is edited there and goes back to the list" do
    project, record = Tenancy::Record.with_tenant("acme") do
      model = Organizations::Model.find_by!(identifier: "notes")
      klass = Organizations::Model::Entry.for(model)
      first = klass.create!(title: "First")
      klass.create!(title: "Hello")
      [ model.project, first ]
    end
    sign_in_tenant
    within("#home-tables") { press "Note" }
    loading_panel { click_js("tbody a[href*='record=#{record.id}']") }
    within("#record_panel") { activate_nav "Open" }
    assert_current_path tenant_record_path(project, "notes", record.id)
    assert_no_selector "#record_panel"
    assert_selector "main h1", text: "First"
    shortcut "ArrowDown"
    assert_selector "main h1", text: "Hello"

    # One source of the key: the keyboard presses Edit once (the page's own controller no longer does).
    page.execute_script("window.edits = 0; document.querySelector('a[aria-keyshortcuts=E]').addEventListener('click', () => window.edits++)")
    shortcut "e"
    assert_current_path(%r{/edit$})
    assert_equal 1, evaluate_script("window.edits")
    fill_labeled "Title", with: ""
    submit_form "Save"
    assert_selector "p#record_title-error", text: "can't be blank"
    fill_labeled "Title", with: "Later"
    shortcut "s", ctrlKey: true
    assert_selector "main h1", text: "Later"
    assert_selector "dd", text: "Later"

    shortcut "Escape"
    within("#record_panel") { assert_selector "h2", text: "Later" }
    assert_selector "tbody tr", text: "Later"
  end

  test "choosing a relation in the combobox searches the server" do
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      customers = project.models.create!(name: "Customer", identifier: "customers")
      customers.model_attributes.create!(name: "Name", identifier: "name", kind: "text")
      assert customers.publish_later
      customers.apply_publication!
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one", related_model: customers.reload)
      assert orders.publish_later
      orders.apply_publication!
      klass = Organizations::Model::Entry.for(customers.reload)
      klass.create!(name: "Loja Aurora")
      klass.create!(name: "Padaria Bom Dia")
    end

    sign_in_tenant
    activate "Order"
    activate "New record"
    within "#record_panel" do
      type_js find("input[role=combobox]"), "pada"
      assert_selector "[role=option]", count: 1
      click_js "[role=option]", text: "Padaria Bom Dia"
      press "Create"
      assert_selector "dd a", text: "Padaria Bom Dia"
      page.execute_script("arguments[0].click()", find_link("Open", exact: true))
    end

    assert_selector "main h1"
    activate "Edit"
    assert_current_path(%r{/edit$})
    # Three levels: the whole trail on a wide screen, only the current page on a phone.
    trail = "header nav[aria-label=Breadcrumb] li"
    assert_selector trail, count: 3
    page.current_window.resize_to(375, 800)
    assert_selector trail, count: 1
    assert_selector "#{trail}:last-child [aria-current=page]", text: "Edit"
    page.current_window.resize_to(1400, 1400)
    assert_selector trail, count: 3
    combo = find("input[role=combobox]")
    page.execute_script("arguments[0].click()", combo)
    assert_selector "input[role=combobox][aria-expanded=true]"
    shortcut "s", on: combo, ctrlKey: true
    assert_no_current_path(%r{/edit$})
    assert_selector "dd a", text: "Padaria Bom Dia"
  end

  test "searching, filtering and sorting the grid and opening a record" do
    project = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Task", identifier: "tasks")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.model_attributes.create!(name: "Stage", identifier: "stage", kind: "enumeration", enum_values: %w[ todo done ])
      assert model.publish_later
      model.apply_publication!
      tasks = Organizations::Model::Entry.for(model.reload)
      tasks.create!(title: "Alpha", stage: "todo")
      tasks.create!(title: "Beta", stage: "done")
      tasks.create!(title: "Gamma", stage: "todo")
      project
    end

    sign_in_tenant
    visit tenant_records_path(project, "tasks")
    assert_equal %w[ Alpha Beta Gamma ], grid_titles

    type_js find("input[name=q]"), "gam"
    # `count:` next to `text:` counts only the matching rows: on its own it does not wait for the search.
    assert_selector "tbody tr", count: 1
    assert_selector "tbody tr", text: "Gamma"
    assert_selector "input[name=q]:focus"
    type_js find("input[name=q]"), ""
    assert_selector "tbody tr", count: 3

    activate "Filter"
    activate "Stage: todo"
    assert_selector "[data-filter=stage]", text: "Stage: todo"
    assert_equal %w[ Alpha Gamma ], grid_titles

    # Sorting morphs the page: a whole load on top of it would lose the scroll and the focus.
    execute_script("addEventListener('beforeunload', () => sessionStorage.setItem('page_left', 'yes'))")
    activate "Title"
    assert_selector "th[aria-sort=ascending]", text: "Title"
    assert_nil evaluate_script("sessionStorage.getItem('page_left')")
    activate "Title"
    assert_selector "th[aria-sort=descending]", text: "Title"
    assert_equal %w[ Gamma Alpha ], grid_titles

    open_row "Gamma"
    within("#record_panel") { assert_selector "h2", text: "Gamma" }
    open_row "Alpha"
    within("#record_panel") { assert_selector "h2", text: "Alpha" }
    go_back
    within("#record_panel") { assert_selector "h2", text: "Gamma" }
    assert_selector "tbody tr[aria-current=true]", text: "Gamma"
    go_back
    assert_no_current_path(/record=/)
    assert_selector "#record_panel:empty", visible: :all
    assert_no_selector "tbody tr[aria-current]"

    open_row "Alpha"
    within("#record_panel") { assert_selector "h2", text: "Alpha" }
    assert_current_path(/record=\d+/)
    assert_current_path(/sort=title/)
    assert_selector "tbody tr", count: 2

    refresh
    within("#record_panel") { assert_selector "h2", text: "Alpha" }
    keys :escape
    assert_selector "#record_panel:empty", visible: :all
    assert_no_current_path(/record=/)
    assert_current_path(/filter/)
    assert_equal %w[ Gamma Alpha ], grid_titles
    assert_selector "tbody tr:has(td[data-editor=open] a:focus) td:nth-child(3)", text: "Alpha"
  end

  test "editing values in place in the grid with the keyboard and the mouse" do
    project, task = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Task", identifier: "tasks")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true)
      model.model_attributes.create!(name: "Stage", identifier: "stage", kind: "enumeration", enum_values: %w[ todo done ])
      model.model_attributes.create!(name: "Done", identifier: "done", kind: "boolean")
      model.model_attributes.create!(name: "Due", identifier: "due", kind: "date")
      assert model.publish_later
      model.apply_publication!
      tasks = Organizations::Model::Entry.for(model.reload)
      task = tasks.create!(title: "Alpha", stage: "todo", done: false)
      tasks.create!(title: "Beta", stage: "done", done: true)
      [ project, task ]
    end
    title = "td[data-cell='#{task.id}_title']"

    sign_in_tenant
    visit tenant_records_path(project, "tasks")
    await_window_focus
    find(title).click
    assert_focused title
    assert_selector "#record_panel:empty", visible: :all

    find(title).double_click
    assert_selector "#{title} input:focus"
    keys "Alpha 1", :enter
    assert_answered title
    assert_selector "#{title} [data-display]", text: "Alpha 1"
    assert_no_selector "#{title} input"
    assert_focused title
    assert_no_current_path(/record=/)
    assert_equal "Alpha 1", saved(project, task).title

    keys :enter, "Nope", :escape
    assert_selector "#{title} [data-display]", text: "Alpha 1"
    assert_no_selector "#{title} input"
    assert_focused title
    assert_equal "Alpha 1", saved(project, task).title

    keys :enter, "Alpha 2", :tab
    assert_focused "td[data-cell='#{task.id}_stage']"
    assert_answered title
    assert_selector "#{title} [data-display]", text: "Alpha 2"
    assert_equal "Alpha 2", saved(project, task).title

    keys :left, :enter, [ :control, "a" ], :backspace, :enter
    assert_selector "#{title} input[aria-invalid=true]:focus"
    assert_selector "#{title} p", text: "can't be blank"
    keys :escape
    assert_selector "#{title} [data-display]", text: "Alpha 2"
    assert_no_selector "#{title} p"
    assert_equal "Alpha 2", saved(project, task).title

    keys :right, :enter
    find("td[data-cell='#{task.id}_stage'] select").select("done")
    keys :enter
    assert_answered "td[data-cell='#{task.id}_stage']"
    assert_selector "td[data-cell='#{task.id}_stage'] [data-display]", text: "done"
    assert_equal "done", saved(project, task).stage

    keys :right, :space
    assert_answered "td[data-cell='#{task.id}_done']"
    assert_selector "td[data-cell='#{task.id}_done'] [data-display]", text: "Yes"
    assert_focused "td[data-cell='#{task.id}_done']"
    assert_equal true, saved(project, task).done

    execute_script("window.realFetch = window.fetch; window.fetch = () => Promise.reject(new TypeError('offline'))")
    keys :left, :left, :enter, "Offline", :enter
    assert_selector "#toasts [role=alert]", text: "Could not save the value. Try again."
    assert_selector "#{title} [data-display]", text: "Alpha 2"
    assert_focused title
    execute_script("window.fetch = () => Promise.resolve(new Response('boom', { status: 500, headers: { 'Content-Type': 'text/html' } }))")
    keys :enter, "Broken", :enter
    assert_selector "#toasts [role=alert]", count: 2
    assert_selector "#{title} [data-display]", text: "Alpha 2"
    assert_selector "th", text: "Title"
    execute_script("window.fetch = window.realFetch")
    assert_equal "Alpha 2", saved(project, task).title

    keys :right, :right, :down
    assert_focused "td[data-cell='#{task.id + 1}_done']"
    keys :up, :right, :enter
    within("#record_panel") { assert_field "Due" }
    assert_current_path(/record=#{task.id}&edit=1|edit=1&record=#{task.id}/)
    assert_selector "tbody tr[aria-current=true] #{title}"
  end

  test "an answer that lands as the person moves on keeps the focus, and Enter on a cell still saving waits for it" do
    project = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Task", identifier: "tasks")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.model_attributes.create!(name: "Stage", identifier: "stage", kind: "text")
      assert model.publish_later
      model.apply_publication!
      Organizations::Model::Entry.for(model.reload).create!(title: "Alpha", stage: "todo")
      project
    end
    title = "tbody tr:first-child td:nth-child(3)"
    stage = "tbody tr:first-child td:nth-child(4)"

    sign_in_tenant
    visit tenant_records_path(project, "tasks")
    # As the stream is added (before the next frame) the focus moves to the next cell, as an arrow
    # pressed while the answer arrives would.
    execute_script(<<~JS, stage)
      new MutationObserver((records, observer) => {
        if (!records.some((record) => [ ...record.addedNodes ].some((node) => node.localName === "turbo-stream"))) return
        observer.disconnect()
        document.querySelector(arguments[0]).focus()
      }).observe(document.documentElement, { childList: true })
    JS
    find(title).double_click
    keys "Alpha 1", :enter
    assert_no_selector "#{title} > form", visible: :all
    frames = "requestAnimationFrame(() => requestAnimationFrame(() => arguments[1](document.activeElement.matches(arguments[0]))))"
    assert evaluate_async_script(frames, stage)

    # Enter on a cell still saving opens its editor when the answer arrives, with the value saved.
    execute_script("window.realFetch = window.fetch; window.fetch = (...args) => new Promise((resolve) => { window.release = () => resolve(window.realFetch(...args)) })")
    await_window_focus
    find(title).click
    keys :enter, "Alpha 2", :enter, :enter
    assert_no_selector "#{title} input"
    execute_script("window.release(); window.fetch = window.realFetch")
    assert_selector "#{title} input:focus"
    assert_eventually("the editor did not open with the saved value") { find("#{title} input").value == "Alpha 2" }
  end

  test "a group mate's write shows up in the open grid, and the mate shows up in the header" do
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
    Tenancy::Record.with_tenant("acme") do
      owner = Organizations::User.find_by!(email: platform_users(:one).email)
      Organizations::User.create!(first_name: "Ana", last_name: "Silva", email: "ana@example.com", password: "password",
        skip_default_group: true).memberships.create!(group: owner.groups.first)
    end

    sign_in_tenant
    within("#home-tables") { press "Note" }
    assert_no_selector "tbody tr"

    using_session(:ana) do
      sign_in_tenant "ana@example.com"
      within("#home-tables") { press "Note" }
      assert_selector "header [role=img][aria-label='#{platform_users(:one).first_name} #{platform_users(:one).last_name}']"
    end
    assert_selector "header [role=group][aria-label='Also in this table'] [role=img][aria-label='Ana Silva']"

    activate "New record"
    within("#record_panel") { fill_labeled "Title", with: "Draft" }
    using_session(:ana) do
      activate "New record"
      within("#record_panel") do
        fill_labeled "Title", with: "From Ana"
        press "Create"
        assert_selector "h2", text: "From Ana"
      end
    end
    assert_selector "tbody tr", text: "From Ana"
    within("#record_panel") { assert_field "Title", with: "Draft" }

    await_window_focus
    find("tbody tr", text: "From Ana").find("td:nth-child(3)").click
    keys :enter
    find("tbody td:nth-child(3) input").send_keys("Mine")
    using_session(:ana) do
      activate "New record"
      within("#record_panel") do
        fill_labeled "Title", with: "Second"
        press "Create"
        assert_selector "h2", text: "Second"
      end
    end
    assert_selector "tbody tr", text: "Second"
    assert_eventually("the open editor lost its value") { find("tbody td:nth-child(3) input").value == "Mine" }

    using_session(:ana) { activate_nav "Home" }
    assert_no_selector "header [aria-label='Ana Silva']"
  ensure
    ActiveJob::Base.queue_adapter = previous_adapter
  end

  test "selecting rows, editing a field on them and deleting them with Undo" do
    project = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Task", identifier: "tasks")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.model_attributes.create!(name: "Stage", identifier: "stage", kind: "enumeration", enum_values: %w[ todo done ])
      assert model.publish_later
      model.apply_publication!
      tasks = Organizations::Model::Entry.for(model.reload)
      %w[ Alpha Beta Gamma Delta ].each { |title| tasks.create!(title:, stage: "todo") }
      project
    end

    sign_in_tenant
    visit tenant_records_path(project, "tasks")
    assert_no_selector "[role=toolbar]"
    await_window_focus
    box("Alpha").click
    box("Gamma").click(:shift)
    assert_selector "tbody tr[data-selected]", count: 3
    assert_selector "[role=toolbar]", text: "3 selected"
    assert_eventually("the header box is not mixed") { evaluate_script("document.querySelector('thead input').indeterminate") }
    box("Beta").click
    assert_selector "[role=toolbar]", text: "2 selected"

    click_on "Edit field"
    within "dialog[open]" do
      assert_selector "h2", text: "Edit 2 records"
      select "Stage", from: "Field"
      select "done", from: "New value"
      click_on "Apply"
    end
    assert_no_selector "dialog[open]"
    assert_selector "#toasts", text: "2 records updated"
    assert_no_selector "[role=toolbar]"
    assert_selector "tbody tr", text: /Alpha\s*done/
    assert_selector "tbody tr", text: /Beta\s*todo/
    assert_selector "tbody tr", text: /Gamma\s*done/

    find("thead input[type=checkbox]").click
    assert_selector "[role=toolbar]", text: "4 selected"
    keys :escape
    assert_no_selector "[role=toolbar]"
    assert_no_selector "tbody tr[data-selected]"

    box("Alpha").click
    box("Delta").click
    within("[role=toolbar]") { click_on "Delete" }
    assert_selector "#toasts", text: "2 records deleted"
    assert_equal %w[ Beta Gamma ], grid_titles
    assert_no_selector "[role=toolbar]"
    within("#toasts") { press "Undo" }
    assert_selector "#toasts", text: "2 records restored"
    assert_equal %w[ Alpha Beta Gamma Delta ], grid_titles
  end

  test "the search in a related list dims while it runs and offers Try again when it fails" do
    project, customer = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      customers = project.models.create!(name: "Customer", identifier: "customers")
      customers.model_attributes.create!(name: "Name", identifier: "name", kind: "text")
      assert customers.publish_later
      customers.apply_publication!
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one", related_model: customers.reload)
      assert orders.publish_later
      orders.apply_publication!
      [ project, Organizations::Model::Entry.for(customers.reload).create!(name: "Loja Aurora") ]
    end
    sign_in_tenant
    visit tenant_record_path(project, "customers", customer.id)
    search = "record-relation-search"
    results = "[data-frame-search-target=frame]"

    page.execute_script("window.realFetch = window.fetch; window.fetch = () => new Promise(() => {})")
    fill_labeled search, with: "a"
    assert_selector "#{results}[aria-busy=true]"

    page.execute_script("window.fetch = () => Promise.reject(new TypeError('offline'))")
    fill_labeled search, with: "ab"
    assert_selector "#{results} [role=alert]", text: "The search did not finish"
    assert_no_selector "#{results}[aria-busy]"

    page.execute_script("window.fetch = window.realFetch")
    click_js "#{results} button", text: "Try again"
    assert_no_selector "#{results} [role=alert]"
    assert_no_selector "#{results}[aria-busy]"
    assert_field search, with: "ab"
  end

  test "the history of a record: written on its page, read in the History tab and from the panel, on a phone too" do
    project = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      customers = project.models.create!(name: "Customer", identifier: "customers")
      customers.model_attributes.create!(name: "Name", identifier: "name", kind: "text", history_values: true)
      customers.model_attributes.create!(name: "Note", identifier: "note", kind: "text")
      assert customers.publish_later
      customers.apply_publication!
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(name: "Customer", identifier: "customer", kind: "relation", cardinality: "n_to_one", related_model: customers.reload)
      assert orders.publish_later
      orders.apply_publication!
      project
    end
    name = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email).name }
    sign_in_tenant
    visit new_tenant_record_path(project, "customers")
    fill_labeled "Name", with: "Loja Aurora"
    submit_form "Create"
    assert_selector "main h1", text: "Loja Aurora"
    shortcut "e"
    assert_current_path(%r{/edit$})
    fill_labeled "Name", with: "Loja Aurora Centro"
    fill_labeled "Note", with: "Call before delivering"
    submit_form "Save"
    assert_selector "main h1", text: "Loja Aurora Centro"
    record = Tenancy::Record.with_tenant("acme") { Organizations::Model::Entry.for(project.models.find_by!(identifier: "customers")).sole }

    # The tab loads in the frame, dimmed while it comes, without reloading the page.
    frame = "turbo-frame#record_page_relations"
    assert_selector "#{frame} nav a[aria-current=page]", text: "Order"
    page.execute_script("window.samePage = true; window.realFetch = window.fetch; window.fetch = (...args) => new Promise((resolve) => { window.release = () => resolve(window.realFetch(...args)) })")
    click_js "#{frame} nav a", text: "History"
    assert_selector "#{frame}[aria-busy=true]"
    page.execute_script("window.release(); window.fetch = window.realFetch")
    assert_selector "#{frame} nav a[aria-current=page]", text: "History"
    assert_no_selector "#{frame}[aria-busy]"
    assert page.evaluate_script("window.samePage")
    assert_current_path tenant_record_path(project, "customers", record.id, tab: "history")
    within("[data-history-timeline=full]") do
      assert_selector "li [data-sentence]", text: "#{name} edited 2 fields"
      assert_selector "li [data-sentence]", text: "#{name} created the record"
      assert_selector "[data-history-changes] > div", text: /Name\s*Loja Aurora\s*→\s*(to\s*)?Loja Aurora Centro/
      assert_selector "[data-history-changes] > div", text: /Note\s*Changed, value not kept/
      assert_no_text "System"
    end
    assert_selector "#{frame} nav a[aria-current=page] span", text: "2"

    # View in Activity: the Activity filtered by the project, the model and the record.
    activity = find("a", text: "View in Activity")
    page.execute_script("arguments[0].click()", activity)
    assert_selector "[data-filter=project]"
    assert_selector "[data-filter=model]", text: "Customer"
    assert_selector "[data-filter=auditable_id]", text: "Customer ##{record.id}"
    assert_selector "[data-activity-feed] li[data-record-id]", count: 2

    # The sheet of an event goes back to the record.
    click_js "[data-activity-feed] li[data-record-id] a", text: "Customer ##{record.id}", match: :first
    assert_selector "#record_panel [data-history-changes]"
    page.execute_script("arguments[0].click()", find("#record_panel a", text: "Open in the record"))
    assert_current_path tenant_record_path(project, "customers", record.id, tab: "history")

    # The panel: History is its last tab and loads its own skeleton, in the panel's frame.
    visit tenant_records_path(project, "customers", record: record.id)
    assert_selector "#record_panel nav a", text: "History"
    height = page.evaluate_script("document.querySelector('#record_panel section').getBoundingClientRect().height")
    page.execute_script("window.realFetch = window.fetch; window.fetch = (...args) => new Promise((resolve) => { window.release = () => resolve(window.realFetch(...args)) })")
    click_js "#record_panel nav a", text: "History"
    assert_selector "#record_panel [data-history-skeleton] li", count: 5
    assert_equal height, page.evaluate_script("document.querySelector('#record_panel section').getBoundingClientRect().height")
    page.execute_script("window.release(); window.fetch = window.realFetch")
    assert_selector "#record_panel nav a[aria-current=page]", text: "History"
    assert_selector "#record_panel [data-history-timeline=summary] li[data-event-id]", count: 2
    assert_selector "#record_panel [data-history-timeline=summary] li[data-more] a", text: "View full history"
    assert_selector "#record_panel [data-history-timeline=summary] [data-sentence]", text: "#{name} edited Name and Note"
    page.execute_script("arguments[0].click()", find("#record_panel a", text: "View full history"))
    assert_current_path tenant_record_path(project, "customers", record.id, tab: "history")
    assert_selector "#{frame} nav a[aria-current=page]", text: "History"

    page.current_window.resize_to(375, 800)
    visit tenant_record_path(project, "customers", record.id)
    tab = find("#{frame} nav a", text: "History")
    page.execute_script("arguments[0].scrollIntoView({ inline: 'nearest' })", tab)
    page.execute_script("arguments[0].click()", tab)
    assert_selector "#{frame} nav a[aria-current=page]", text: "History"
    assert_selector "[data-history-changes] > div", text: /Loja Aurora Centro/
    assert_selector "[data-history-timeline] [data-mobile-meta] time"
    assert_no_selector "[data-history-timeline] [data-time]"
    assert page.evaluate_script("document.documentElement.scrollWidth <= document.documentElement.clientWidth")
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "the loading panel keeps the header, title, tabs and first row where the record puts them" do
    record = Tenancy::Record.with_tenant("acme") do
      Organizations::Model::Entry.for(Organizations::Model.find_by!(identifier: "notes")).create!(title: "First")
    end
    sign_in_tenant
    within("#home-tables") { press "Note" }
    click_js "tbody a[href*='record=#{record.id}']"
    assert_selector "#record_panel h2", text: "First"
    edges = <<~JS.gsub("\n", " ")
      (() => {
        const panel = document.querySelector("#record_panel > section");
        const top = (el) => Math.round(el.getBoundingClientRect().top);
        const bottom = (el) => Math.round(el.getBoundingClientRect().bottom);
        const blocks = panel.children;
        return [ bottom(blocks[0]), bottom(blocks[1]), bottom(blocks[2]), top(panel.querySelector("dl > div, .grid")) ];
      })()
    JS
    loaded = page.evaluate_script(edges)

    page.execute_script("document.getElementById('record_panel').replaceChildren(document.querySelector('template[data-record-panel-target=skeleton]').content.cloneNode(true))")
    assert_selector "#record_panel section[aria-busy=true]"
    assert_equal loaded, page.evaluate_script(edges), "header, title row, tabs and first row (bottom, bottom, bottom, top) move when the record arrives"
  end

  private
  # Types through an input event (native keys get lost now and then in headless Chrome).
  def box(title) = find("tbody tr", text: title).find("input[type=checkbox]")

  def open_row(text) = find("tbody tr", text:).find("td[data-editor=open] a").click

  # The server's cell replaced the one saving (that one keeps its form, hidden, until the answer).
  def assert_answered(cell)
    assert_no_selector "#{cell} > form", visible: :all
  end

  def assert_focused(selector)
    assert_selector "#{selector}:focus"
  end

  def saved(project, record)
    Tenancy::Record.with_tenant("acme") { Organizations::Model::Entry.for(project.models.find_by!(identifier: "tasks")).find(record.id) }
  end

  def publish_notes
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true)
      model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      assert model.publish_later
      model.apply_publication!
    end
  end

  def grid_titles = all("tbody td:nth-child(3)").map(&:text)

  # To the page, not to a field: the panel's ↑/↓ and Esc.
  def keys(*keys) = native_keys(*keys)

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end
end
