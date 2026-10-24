require "application_system_test_case"

class TenantCommandPaletteTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @project, @record = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      [ project, Organizations::Model::Entry.for(model.reload).create!(title: "Alpha") ]
    end
    @was = Rails.configuration.x.new_interface
    Rails.configuration.x.new_interface = true
  end

  teardown do
    Rails.configuration.x.new_interface = @was
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "keyboard only: open with Ctrl+K, go to a table, find a record and run an action of the page" do
    sign_in_tenant
    visit tenant_project_path(@project)

    shortcut
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_equal "combobox", focused[:role]

    press_key "not"
    assert_selector "[role=option][aria-selected=true]", text: "Note"
    press_key :enter
    assert_current_path tenant_records_path(@project, "notes")
    assert_no_selector "dialog[aria-label='Command palette'][open]"

    shortcut
    press_key "alph"
    assert_selector "[role=option]", text: "##{@record.id} · Alpha"
    assert_selector "[role=option][aria-selected=true]", text: "##{@record.id} · Alpha"
    press_key :enter
    assert_current_path tenant_record_path(@project, "notes", @record.id)

    visit tenant_records_path(@project, "notes")
    shortcut
    press_key "new"
    assert_selector "[role=group] [role=option]", text: "New"
    press_key :enter
    assert_current_path new_tenant_record_path(@project, "notes")
  end

  test "Escape closes it and gives the focus back, and the sidebar button opens it" do
    sign_in_tenant
    visit tenant_project_path(@project)

    find("aside button[aria-label='Search or go to…']").send_keys(:enter)
    assert_selector "dialog[aria-label='Command palette'][open]"
    press_key "zzzz"
    assert_selector "dialog[open] p", text: "Nothing found"

    press_key :escape
    assert_no_selector "dialog[aria-label='Command palette'][open]"
    assert_equal "Search or go to…", focused[:"aria-label"]

    shortcut
    assert_selector "dialog[aria-label='Command palette'][open]"
    shortcut
    assert_no_selector "dialog[aria-label='Command palette'][open]"
  end

  test "a member does not find the tables or the records the permissions do not reach" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    sign_in_tenant("member@example.com")
    visit tenant_root_path

    shortcut
    assert_selector "dialog[aria-label='Command palette'][open] [role=option]", text: "Account"
    assert_no_selector "dialog[open] [role=option]", text: "Users"
    press_key "note"
    assert_selector "dialog[open] p", text: "Nothing found"
    page.driver.browser.action.key_down(:control).send_keys("a").key_up(:control).send_keys("alpha").perform
    assert_selector "dialog[open] p", text: "Nothing found"
    assert_no_selector "dialog[open] [role=option]"
  end

  test "on a narrow screen the drawer opens it and going somewhere closes everything" do
    sign_in_tenant
    page.current_window.resize_to(375, 800)
    visit tenant_project_path(@project)

    find("button[aria-label='Open navigation']").click
    within("dialog[open]") { find("button[aria-label='Search or go to…']").click }
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=, 375

    press_key "note"
    press_key :enter
    assert_current_path tenant_records_path(@project, "notes")
    assert_no_selector "dialog[open]"
  end

  private

  # Ctrl+K reaches the page whether or not a field has the focus.
  def shortcut
    page.driver.browser.action.key_down(:control).send_keys("k").key_up(:control).perform
  end

  def press_key(*keys)
    page.driver.browser.action.send_keys(*keys).perform
  end

  def focused
    page.driver.browser.switch_to.active_element
  end
end
