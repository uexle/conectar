require "application_system_test_case"

class TenantRecordsTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @photo = Rails.root.join("tmp/system-photo.png")
    File.binwrite(@photo, mini_png)
    publish_notes
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    File.delete(@photo) if @photo.exist?
    destroy_tenant "acme"
    Platform::Organization.delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "creating, editing and deleting records in the panel beside the grid" do
    sign_in_tenant
    activate "Note"
    activate "New record"
    assert_current_path(/record=new/)
    within "#record_panel" do
      assert_selector "h2", text: "New record"
      assert_equal "record_title", evaluate_script("document.activeElement.id")
      fill_labeled "Title", with: "Hello"
      attach_file "Photo", @photo, make_visible: true
      find_field("Title").send_keys([ :control, :enter ])
    end
    assert_selector "tbody tr", text: "Hello"
    within "#record_panel" do
      assert_field "Title", with: ""
      assert_equal "record_title", evaluate_script("document.activeElement.id")
      fill_labeled "Title", with: "World"
      click_on "Create"
      assert_selector "h2", text: "World"
    end
    assert_selector "tbody tr[aria-current=true]", text: "World"
    assert_current_path(/record=\d+/)

    within("#record_panel") { click_on "Edit" }
    within "#record_panel" do
      fill_labeled "Title", with: ""
      click_on "Save"
      assert_selector "p#record_title-error", text: "can't be blank"
      assert_selector "input#record_title[aria-invalid=true]"
      assert_equal "record_title", evaluate_script("document.activeElement.id")
      fill_labeled "Title", with: "Later"
      click_on "Save"
      assert_selector "h2", text: "Later"
    end
    assert_selector "tbody tr[aria-current=true]", text: "Later"

    keys :arrow_up
    within("#record_panel") { assert_selector "h2", text: "Hello" }
    assert_selector "tbody tr[aria-current=true]", text: "Hello"
    within("#record_panel") { assert_text "photo.png" }
    keys :arrow_down
    within("#record_panel") { assert_selector "h2", text: "Later" }

    within("#record_panel") { click_on "Delete" }
    submit_open_dialog "Delete"
    assert_no_selector "tbody tr", text: "Later"
    assert_selector "#record_panel:empty", visible: :all
    assert_no_current_path(/record=/)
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
      find("input[role=combobox]").send_keys("pada")
      assert_selector "[role=option]", count: 1, text: "Padaria Bom Dia"
      find("[role=option]", text: "Padaria Bom Dia").click
      click_on "Create"
      assert_selector "dd a", text: "Padaria Bom Dia"
    end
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

    find("input[name=q]").send_keys("gam")
    assert_selector "tbody tr", count: 1, text: "Gamma"
    assert_equal "q", evaluate_script("document.activeElement.name")
    find("input[name=q]").send_keys(*([ :backspace ] * 3))
    assert_selector "tbody tr", count: 3

    activate "Filter"
    activate "Stage: todo"
    assert_selector "[data-filter=stage]", text: "Stage: todo"
    assert_equal %w[ Alpha Gamma ], grid_titles

    activate "Title"
    assert_selector "th[aria-sort=ascending]", text: "Title"
    activate "Title"
    assert_selector "th[aria-sort=descending]", text: "Title"
    assert_equal %w[ Gamma Alpha ], grid_titles

    find("tbody tr", text: "Gamma").click
    within("#record_panel") { assert_selector "h2", text: "Gamma" }
    find("tbody tr", text: "Alpha").click
    within("#record_panel") { assert_selector "h2", text: "Alpha" }
    go_back
    within("#record_panel") { assert_selector "h2", text: "Gamma" }
    assert_selector "tbody tr[aria-current=true]", text: "Gamma"
    go_back
    assert_no_current_path(/record=/)
    assert_selector "#record_panel:empty", visible: :all
    assert_no_selector "tbody tr[aria-current]"

    find("tbody tr", text: "Alpha").click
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
    assert_equal "Alpha", evaluate_script("document.activeElement.closest('tr').querySelector('td:nth-child(2)').textContent").strip
  end

  private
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

  def grid_titles = all("tbody td:nth-child(2)").map(&:text)

  # To the page, not to a field: the panel's ↑/↓ and Esc.
  def keys(*keys) = page.driver.browser.action.send_keys(*keys).perform

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end
end
