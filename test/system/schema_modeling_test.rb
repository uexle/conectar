require "application_system_test_case"

class SchemaModelingTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    @previous_adapter = ActiveJob::Base.queue_adapter
    provision_organization(platform_users(:one), "acme")
    ActiveJob::Base.queue_adapter = :inline
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    page.current_window.resize_to(1400, 1400)
    ActiveJob::Base.queue_adapter = @previous_adapter
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "publishing a model: three fields and a relation without leaving the builder" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") do
      Organizations::Project.order(:id).first.models.create!(name: "Customer", identifier: "customers").model_attributes.create!(name: "Name", kind: "text")
    end
    activate "Structure"
    assert_selector "#schema-canvas li[data-schema-canvas-target=card]", count: 1, text: /Customer.*Name/m

    page.current_window.resize_to(375, 812)
    page.execute_script("arguments[0].focus()", find_button("New table"))
    native_keys :tab
    assert evaluate_script(<<~JS), "Tab focuses the table below the top toolbar"
      (() => {
        const link = document.activeElement
        const box = link.getBoundingClientRect()
        return link.matches("#schema-canvas li a:focus-visible") &&
          box.top >= document.querySelector("#schema-canvas [data-schema-canvas-target=toolbar]").getBoundingClientRect().bottom &&
          getComputedStyle(link).outlineStyle === "solid"
      })()
    JS
    page.current_window.resize_to(1400, 1400)
    activate "New table"
    within "dialog[open]" do
      assert_no_field "Identifier"
      fill_labeled "Name", with: "Anotação"
    end
    submit_open_dialog "Create"

    assert_selector "#schema-canvas li[aria-current=page]", text: "Anotação"
    assert_field "Identifier", with: /anotacao_[a-z0-9]{6}/, disabled: true
    assert_text "ID"
    assert_text "Created at"
    assert_text "Updated at"
    assert_text "Draft"
    assert_text "No fields yet"
    page.execute_script("window.builderVisit = 'same page'")

    add_field "Title"
    add_field "Points", kind: "Integer"
    add_field "Done", kind: "Boolean"
    add_field("Stage", kind: "Enumeration") do
      fill_in "Value", with: "Open"
      # The test asserts the focus the native click gives the choice.
      await_window_focus
      find("button[aria-label='Color: Neutral']").click
      find("label[title=Highlight]").click
      assert_selector "button[aria-label='Color: Highlight']", focused: true
      assert_selector "button[aria-label='Color: Highlight'] span.bg-ui-accent"
      assert_no_selector "[role=radiogroup]"
    end
    add_field("Customer", kind: "Relation") do
      select "Customer", from: "Related table"
      select "Many to one", from: "Relation"
    end

    within("ul[aria-label=Fields]") { assert_text(/Title.*Points.*Done.*Stage.*Customer/m) }
    within("#schema-canvas li[aria-current=page]") { assert_text(/Title.*Points.*Done.*Stage.*Customer\s*→ Customer/m) }
    assert_selector "#schema-canvas g[data-schema-canvas-target=edge][data-row='4']", count: 1
    assert_equal "same page", page.evaluate_script("window.builderVisit")
    assert_no_selector "#publication-review-panel", visible: true
    # The chip stays on the canvas toolbar's line and clear of it, at 1280 and 1440 px.
    [ 1280, 1440 ].each do |width|
      page.current_window.resize_to(width, 900)
      assert_eventually("the chip leaves the toolbar's line at #{width} px") do
        bars = page.evaluate_script(<<~JS)
          (() => { const box = (el) => el.getBoundingClientRect();
            const tools = box(document.querySelector("#schema-canvas [data-schema-canvas-target=toolbar]"));
            const chip = box(document.getElementById("publication-review-toggle"));
            return { top: Math.abs(chip.top - tools.top), gap: chip.left - tools.right }; })()
        JS
        bars["top"] <= 4 && bars["gap"] >= 8
      end
    end
    page.current_window.resize_to(1400, 1400)
    open_publication_review "Publish draft"
    within("#publication-review-panel") do
      assert_text "Create the table with 5 fields"
      press "Publish"
    end
    assert_selector "#publication-review[data-state=published]", text: "Published"
    assert_no_selector "#publication-review-toggle"
    assert_no_selector "#publication-review button, #publication-review [aria-haspopup]"

    activate "Zoom in"
    assert_selector "output[data-schema-canvas-target=zoom]", text: "110%"
    # Zoomed in, the other table can be off the view: the focus on its link brings it in.
    card = find("#schema-canvas li[data-schema-canvas-target=card]:not([aria-current])", text: "Customer", visible: :all)
    page.execute_script("arguments[0].focus()", card.find("a", text: "Customer", visible: :all))
    assert_selector "#schema-canvas li[data-schema-canvas-target=card]:not([aria-current])", text: "Customer"
    left = card.evaluate_script("this.style.left")
    page.driver.browser.action.move_to(card.find("a", text: "Customer").native).click_and_hold.move_by(30, 20).move_by(30, 20).release.perform
    assert_eventually("the card did not move") { card.evaluate_script("this.style.left") != left }
    assert_selector "#schema-canvas li[aria-current=page]", text: "Anotação"

    card.find("a", text: "Customer").click
    assert_selector "#schema-canvas li[aria-current=page] > div a", text: "Customer"
    assert_selector "ul[aria-label=Fields] li", count: 1, text: "Name"
    assert_selector "output[data-schema-canvas-target=zoom]", text: "110%"
    activate "Organize"
    assert_selector "output[data-schema-canvas-target=zoom]", text: "100%"
  end

  test "pinching the diagram on a narrow touch screen updates its zoom without opening a table" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      project.models.create!(name: "Customer", identifier: "customers")
      project
    end
    browser = page.driver.browser
    browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 800, deviceScaleFactor: 1, mobile: false)
    visit tenant_models_url(project)

    zoom = "output[data-schema-canvas-target=zoom]"
    assert_selector zoom, text: "100%"
    canvas = box_of("#schema-canvas")
    assert_in_delta canvas["right"] - 16, box_of("[data-transition-part=canvas-new-table]")["right"], 1
    assert_in_delta canvas["bottom"] - 12, box_of("button[aria-label='Zoom in']")["bottom"], 1
    activate "Zoom in"
    assert_selector zoom, text: "110%"
    activate "Zoom out"
    assert_selector zoom, text: "100%"

    browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 800, deviceScaleFactor: 1, mobile: true)
    browser.execute_cdp("Emulation.setTouchEmulationEnabled", enabled: true, maxTouchPoints: 2)
    visit tenant_models_url(project)
    assert_selector zoom, text: "100%"

    card = find("#schema-canvas a", text: "Customer")
    x, y = card.evaluate_script("(({ x, y, height }) => [x + 8, y + height / 2])(this.getBoundingClientRect())").map(&:round)
    first = { id: 0, x:, y: }
    second = { id: 1, x: x + 80, y: }
    # Chrome reads the speed of a released touch from the event timestamps: a pinch let go while the
    # fingers still move starts a fling, and the tap at the end then only stops the fling, without a
    # click. The moves carry timestamps 100 ms apart, ending a second before the release.
    start = Time.now.to_f - 1.5
    touch = ->(type, points, step) { browser.execute_cdp("Input.dispatchTouchEvent", type:, touchPoints: points, timestamp: start + step / 10.0) }
    touch.("touchStart", [ first, second ], 0)
    touch.("touchMove", [ first, second.merge(x: x + 100) ], 1)
    assert_selector zoom, text: "125%"
    touch.("touchMove", [ first, second.merge(x: x + 160) ], 2)
    assert_selector zoom, text: "150%"
    touch.("touchMove", [ first, second.merge(x: x + 40) ], 3)
    assert_selector zoom, text: "50%"
    browser.execute_cdp("Input.dispatchTouchEvent", type: "touchEnd", touchPoints: [])

    assert_current_path tenant_models_path(project)
    activate "Organize"
    assert_selector zoom, text: "100%"
    assert_button "Organize"
    assert_button "New table"
    organize = box_of("[data-transition-part=canvas-organize]")
    new_table = box_of("[data-transition-part=canvas-new-table]")
    mobile_zoom = box_of(zoom)
    canvas = box_of("#schema-canvas")
    assert_in_delta canvas["left"] + 16, organize["left"], 1
    assert_in_delta canvas["right"] - 16, new_table["right"], 1
    assert_in_delta new_table["right"], mobile_zoom["right"], 1
    assert_in_delta canvas["bottom"] - 12, mobile_zoom["bottom"], 1
    zoom_in = find_button("Zoom in")
    assert_operator zoom_in.evaluate_script("this.parentElement.offsetWidth"), :<=, 1
    page.execute_script("arguments[0].focus()", zoom_in)
    assert_operator zoom_in.evaluate_script("this.parentElement.offsetWidth"), :>, 1
    page.execute_script("arguments[0].blur()", zoom_in)
    await_window_focus
    tap = browser.action
    tap.add_pointer_input(:touch, "finger")
    tap.click(find("#schema-canvas a", text: "Customer").native, device: "finger").perform
    assert_no_current_path tenant_models_path(project)
  ensure
    browser&.execute_cdp("Emulation.setTouchEmulationEnabled", enabled: false)
    browser&.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "creating a table from a table that is open" do
    sign_in_tenant
    project, model = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      [ project, project.models.create!(name: "Customer", identifier: "customers") ]
    end
    visit tenant_model_url(project, model)
    assert_selector "#schema-canvas li[aria-current=page]", text: "Customer"
    activate "New table"
    within("dialog[open]") { fill_labeled "Name", with: "Invoice" }
    submit_open_dialog "Create"

    assert_selector "#schema-canvas li[aria-current=page]", text: "Invoice"
    assert_selector "#schema-canvas li[data-schema-canvas-target=card]", count: 2
  end

  test "editing a field in the inspector: error beside it, discard, close, reorder, a unique key and the records" do
    sign_in_tenant
    project, model = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Ticket", identifier: "tickets")
      model.model_attributes.create!(name: "Title", kind: "text")
      model.model_attributes.create!(name: "Code", kind: "integer")
      model.publish_later
      model.apply_publication!
      [ project, model.reload ]
    end

    visit tenant_model_url(project, model)
    open_field "Title"
    assert_selector "ul[aria-label=Fields] a[aria-current=page]", text: "Title"
    assert_focused "#organizations_model_attribute_name"
    assert_equal "Unique", find("[data-schema-attribute-target=unique] label").text
    assert_current_path(/field=/)

    fill_labeled "Name", with: "Subject"
    assert_selector "#model-builder-publish", count: 0, visible: :all
    submit_form "Save"
    within("ul[aria-label=Fields]") { assert_text "Subject" }
    # With the canvas showing, the toast sits at the canvas's bottom right corner; on a phone, above the
    # inspector's foot.
    # Measured once the toast's entrance has settled.
    assert_eventually("the toast sits at the canvas's corner at 1400 px") do
      canvas, toast = box_of("[data-toast-canvas]"), box_of("#toasts [data-flash=notice]")
      (canvas["right"] - toast["right"] - 16).abs <= 1 && (canvas["bottom"] - toast["bottom"] - 16).abs <= 1
    end
    page.current_window.resize_to(1280, 800)
    # With the canvas showing, the inspector is at its narrowest: Discard and Save still share the title's line.
    assert_eventually("Discard and Save sit on the inspector's title line at 1280 px") do
      title, save = box_of("#field-inspector-title"), box_of("button[form=field-inspector-form]")
      save["top"] < title["bottom"] && save["left"] > title["right"]
    end
    assert_eventually("the toast leaves the canvas's corner at 1280 px") do
      canvas, toast = box_of("[data-toast-canvas]"), box_of("#toasts [data-flash=notice]")
      (canvas["right"] - toast["right"] - 16).abs <= 1 && (canvas["bottom"] - toast["bottom"] - 16).abs <= 1
    end
    # On a phone the inspector has no foot: Save sits on the title line, clear of the toast at the bottom.
    page.current_window.resize_to(375, 800)
    assert_eventually("Save is on the inspector's title line, above the toast") do
      box_of("#field-inspector-title")["top"] <= box_of("button[form=field-inspector-form]")["bottom"] &&
        box_of("button[form=field-inspector-form]")["bottom"] < box_of("#toasts [data-flash=notice]")["top"]
    end
    page.current_window.resize_to(1400, 1400)
    assert_selector "ul[aria-label=Fields] a[aria-current=page]", text: "Subject"

    open_field "Code"
    fill_labeled "Default value", with: "abc"
    submit_form "Save"
    within("section[data-mode=field]") { assert_text "does not fit the type" }
    assert_focused "[data-default-kinds=integer] input[aria-invalid=true]"
    # The error comes back as a morph of the same page: only the controls of an integer still show and submit.
    assert_selector "[data-schema-attribute-target=relation]", visible: :hidden
    assert_eventually("more than one default value would submit") { page.evaluate_script("document.querySelectorAll('[name=\"organizations_model_attribute[default_value]\"]:not(:disabled)').length") == 1 }
    activate "Discard"
    within("section[data-mode=field]") { assert_no_text "does not fit the type" }

    shortcut "Escape"
    assert_selector "section[data-mode=table]"
    assert_no_selector "ul[aria-label=Fields] a[aria-current=page]"

    shortcut "ArrowUp", on: find("button[aria-label^='Move Code']"), altKey: true
    assert_selector "[data-field-order-target=status]", text: "Code moved to position 1 of 2.", visible: :all
    within("ul[aria-label=Fields]") { assert_text(/Code.*Subject/m) }
    visit tenant_model_url(project, model)
    within("ul[aria-label=Fields]") { assert_text(/Code.*Subject/m) }

    activate "Key"
    assert_selector "section[data-mode=key]"
    check "Subject"
    check "Code"
    within("section[data-mode=key]") { assert_text "New unique key" }
    submit_form "Create"
    within("#unique-keys") { assert_text "Code + Subject" }
    assert_selector "#model-builder-publish:not([disabled])", visible: :all

    page.current_window.resize_to(375, 812)
    visit tenant_model_url(project, model)
    assert_selector "section[data-mode=table]"
    key_link = find("#unique-keys li a", text: "Code + Subject")
    assert_operator evaluate_script("arguments[0].getBoundingClientRect().height", key_link), :>=, 44

    %w[add-schema-attribute add-schema-unique-key].each do |opener|
      page.execute_script("arguments[0].focus(); arguments[0].click()", find("##{opener}"))
      assert_selector "turbo-frame[aria-modal=true]"
      shortcut "Escape"
      assert_selector "section[data-mode=table]"
      assert_selector "##{opener}:focus"
    end
    page.current_window.resize_to(1400, 1400)

    open_field "Code"
    fill_labeled "Name", with: "Number"
    assert_selector "#model-builder-publish[disabled]", visible: :all
    open_publication_review
    assert_selector "#model-builder-publish-hint:not([hidden])", text: "Save the field before publishing"
    activate "Discard"
    assert_field "Name", with: "Code"
    assert_selector "#model-builder-publish:not([disabled])", visible: :all
    assert_selector "#model-builder-publish-hint[hidden]", visible: :all

    within("nav[aria-label='Data or structure']") { activate_nav "Data" }
    assert_current_path tenant_records_path(project, "tickets")
    within("nav[aria-label='Data or structure']") { activate_nav "Structure" }
    assert_current_path tenant_model_path(project, model)
  end

  test "creating a many-to-many relation" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
    Tenancy::Record.with_tenant("acme") do
      project.models.create!(name: "Doctor", identifier: "doctors")
      project.models.create!(name: "Patient", identifier: "patients")
    end

    activate "Structure"
    open_table "Doctor"
    add_field("Patients", kind: "Relation") do
      select "Patient", from: "Related table"
      select "Many to many", from: "Relation"
      assert_field "Auxiliary table name", disabled: false
      assert_equal "Unique pair", find("[data-schema-attribute-target=unique] label").text
      fill_labeled "Auxiliary table name", with: "Consulta"
    end

    assert_text "Consulta"
    visit tenant_models_url(project)
    open_table "Consulta"
    add_field "Starts at", kind: "Date and time"

    visit tenant_models_url(project)
    open_table "Doctor"
    open_publication_review
    within("#publication-review-panel") { press "Publish" }
    assert_selector "#publication-review[data-state=published]", text: "Published"

    visit tenant_models_url(project)
    open_table "Consulta"
    assert_text "Published"
    assert_text "Starts at"
  end

  test "choosing the display field names related records without publishing" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
    order = Tenancy::Record.with_tenant("acme") do
      customers = project.models.create!(name: "Customer", identifier: "customers")
      customers.model_attributes.create!(name: "Name", identifier: "name", kind: "text")
      customers.model_attributes.create!(name: "Code", identifier: "code", kind: "integer")
      customers.publish_later
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(name: "Customer", identifier: "customer", kind: "relation",
                                      cardinality: "n_to_one", related_model: customers.reload)
      orders.publish_later
      customer = Organizations::Model::Entry.for(customers.reload).create!(name: "Acme Ltd", code: 1234)
      Organizations::Model::Entry.for(orders.reload).create!(customer_id: customer.id)
    end

    visit tenant_record_url(project, "orders", order)
    assert_link "Acme Ltd"

    visit tenant_models_url(project)
    open_table "Customer"
    select "Code", from: "Display field"
    submit_form "Save"
    assert_select "Display field", selected: "Code"
    assert_text "Published"
    assert_no_text "Pending changes"

    visit tenant_record_url(project, "orders", order)
    assert_link "1,234"
  end

  test "the publication moves live in another builder open on the table, and waits for an unsaved field" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
    model = Tenancy::Record.with_tenant("acme") do
      project.models.create!(name: "Customer", identifier: "customers").tap { |customer| customer.model_attributes.create!(name: "Name", kind: "text") }
    end
    visit tenant_model_url(project, model)
    assert_selector "#publication-review-toggle", text: "Publish draft"
    page.execute_script("window.builderVisit = 'same page'; window.streams = 0; " \
                        "document.addEventListener('turbo:before-stream-render', () => window.streams++)")

    using_session(:mate) do
      sign_in_tenant
      visit tenant_model_url(project, model)
      open_publication_review
      within("#publication-review-panel") { press "Publish" }
      assert_selector "#publication-review[data-state=published]", text: "Published"
    end
    assert_selector "#publication-review[data-state=published]", text: "Published"
    assert_no_selector "#publication-review-toggle"

    # A step that fails shows its reason in the pill, opened even though the pill was already there.
    Tenancy::Record.with_tenant("acme") do
      model.reload.update_columns(publication_status: "publishing")
      model.broadcast_publication
    end
    assert_selector "#publication-review[data-state=publishing]", text: "Publishing"
    assert_no_selector "#publication-review-panel"
    Tenancy::Record.with_tenant("acme") do
      model.define_singleton_method(:bump_catalog_version) { raise "Disk full" }
      assert_not model.apply_publication!
    end
    assert_selector "#publication-review-toggle[data-state=error]"
    within("#publication-review-panel") { assert_selector "[role=alert]", text: /Publishing failed\.\s+Disk full/ }
    below = "document.getElementById('publication-review-panel').getBoundingClientRect().top >= document.getElementById('publication-review-toggle').getBoundingClientRect().bottom"
    assert_eventually("the panel opens under its pill, still anchored after the morph") { page.evaluate_script(below) }

    # A field changed and not saved holds the refresh: the edit stays until it is undone.
    open_field "Name"
    fill_labeled "Name", with: "Full name"
    received = page.evaluate_script("window.streams")
    Tenancy::Record.with_tenant("acme") { assert Organizations::Model.find(model.id).publish_later }
    assert_eventually("no refresh yet") { page.evaluate_script("window.streams") > received }
    assert_field "Name", with: "Full name"
    assert_selector "#publication-review-toggle[data-state=error]"

    fill_labeled "Name", with: "Name"
    assert_selector "#publication-review[data-state=published]", text: "Published"
    assert_no_selector "#publication-review-toggle"
    assert_equal "same page", page.evaluate_script("window.builderVisit")
  end

  private
  # A table's card on the canvas: its name is the link (the rows are not). The first test clicks
  # it; here the address is visited, as the click on CI sometimes stays on the page.
  def open_table(name)
    visit find("#schema-canvas li[data-schema-canvas-target=card] > div a", exact_text: name, visible: :all)[:href]
    assert_selector "#schema-canvas li[aria-current=page] > div a", exact_text: name
    assert_link "Add field"
  end

  # The pill opens its popover by script: the first native click on a page can be lost
  # (docs/reference/testing.md), and then the panel never opens.
  def open_publication_review(text = nil)
    page.execute_script("arguments[0].click()", find("#publication-review-toggle", **{ text: }.compact))
    assert_selector "#publication-review-panel"
  end

  def assert_focused(css)
    assert_eventually("focus is not on #{css}") { page.evaluate_script("document.activeElement.matches(#{css.to_json})") }
  end

  # Opens a field of the list in the inspector (a frame visit, the page stays).
  def open_field(name)
    page.execute_script("arguments[0].click()", find("ul[aria-label=Fields] a", text: name))
    assert_selector "section[data-mode=field] h2", text: name
  end

  # "Add field", the inspector's form, Create; then the field is in the list and open.
  def add_field(name, kind: nil)
    activate "Add field"
    assert_selector "section[data-mode=field][data-selected=new]"
    fill_labeled "Name", with: name
    select kind, from: "Type" if kind
    yield if block_given?
    submit_form "Create"
    assert_selector "ul[aria-label=Fields] a[aria-current=page]", text: name
  end
end
