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
    ActiveJob::Base.queue_adapter = @previous_adapter
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "publishing a model: three fields and a relation without leaving the builder" do
    sign_in_tenant
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first.models.create!(name: "Customer", identifier: "customers") }
    activate "Tables"
    open_listing_new
    within "dialog[open]" do
      assert_no_field "Identifier"
      fill_labeled "Name", with: "Anotação"
    end
    submit_open_dialog "Create"

    open_listed_model "Anotação"
    assert_text(/anotacao_[a-z0-9]{6}/)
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
    assert_equal "same page", page.evaluate_script("window.builderVisit")
    assert_text "Pending changes"
    assert_text "Create the table with 5 fields"
    activate_nav "Publish"
    assert_text "Published"
    assert_no_text "Pending changes"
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
    assert_current_path(/field=/)

    fill_labeled "Name", with: "Subject"
    assert_selector "#model-builder-publish", count: 0
    submit_form "Save"
    within("ul[aria-label=Fields]") { assert_text "Subject" }
    assert_selector "ul[aria-label=Fields] a[aria-current=page]", text: "Subject"

    open_field "Code"
    fill_labeled "Default value", with: "abc"
    submit_form "Save"
    within("section[data-mode=field]") { assert_text "does not fit the type" }
    assert_focused "[data-default-kinds=integer] input[aria-invalid=true]"
    # The error comes back as a morph of the same page: only the controls of an integer still show and submit.
    assert_selector "[data-schema-attribute-target=relation]", visible: :hidden
    assert_equal 1, page.evaluate_script("document.querySelectorAll('[name=\"organizations_model_attribute[default_value]\"]:not(:disabled)').length")
    activate "Discard"
    within("section[data-mode=field]") { assert_no_text "does not fit the type" }

    find("body").send_keys(:escape)
    assert_selector "section[data-mode=table]"
    assert_no_selector "ul[aria-label=Fields] a[aria-current=page]"

    find("button[aria-label^='Move Code']").send_keys([ :alt, :arrow_up ])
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
    assert_selector "#model-builder-publish:not([disabled])"

    open_field "Code"
    fill_labeled "Name", with: "Number"
    assert_selector "#model-builder-publish[disabled]"
    assert_text "Save or discard the field before publishing."
    activate "Discard"
    assert_field "Name", with: "Code"
    assert_selector "#model-builder-publish:not([disabled])"
    assert_no_text "Save or discard the field before publishing."

    # The switch fades the page; the transition stays off for the other visits of either page.
    activate_nav "Data"
    assert_current_path tenant_records_path(project, "tickets")
    assert_no_selector "meta[name=turbo-view-transition]", visible: :all
    activate_nav "Structure"
    assert_current_path tenant_model_path(project, model)
    assert_no_selector "meta[name=turbo-view-transition]", visible: :all
  end

  test "creating a many-to-many relation" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
    Tenancy::Record.with_tenant("acme") do
      project.models.create!(name: "Doctor", identifier: "doctors")
      project.models.create!(name: "Patient", identifier: "patients")
    end

    activate "Tables"
    open_listed_model "Doctor"
    add_field("Patients", kind: "Relation") do
      select "Patient", from: "Related table"
      select "Many to many", from: "Relation"
      assert_field "Auxiliary table name", disabled: false
      fill_labeled "Auxiliary table name", with: "Consulta"
    end

    assert_text "Consulta"
    visit tenant_models_url(project)
    open_listed_model "Consulta"
    add_field "Starts at", kind: "Date and time"

    visit tenant_models_url(project)
    open_listed_model "Doctor"
    activate_nav "Publish"
    assert_text "Published"

    visit tenant_models_url(project)
    open_listed_model "Consulta"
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
    open_listed_model "Customer"
    select "Code", from: "Display field"
    submit_form "Save"
    assert_select "Display field", selected: "Code"
    assert_text "Published"
    assert_no_text "Pending changes"

    visit tenant_record_url(project, "orders", order)
    assert_link "1,234"
  end

  private
  # Row click uses Turbo.visit from Stimulus; on CI that sometimes stays on the
  # listing frame. Visit the show URL directly (same contract as the row).
  def open_listed_model(name)
    row = find("tr[aria-label='Open']", text: name)
    visit row["data-listing-row-url-value"]
    assert_link "Add field"
  end

  def assert_focused(css)
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "focus is not on #{css}" unless page.evaluate_script("document.activeElement.matches(#{css.to_json})")
    end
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
