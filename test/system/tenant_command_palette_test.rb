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

  test "keyboard: open with Ctrl+K, go to a table, find a record and run an action of the page" do
    sign_in_tenant
    visit tenant_project_path(@project)

    shortcut
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_equal "combobox", focused[:role]

    type "not"
    assert_selector "[role=option][aria-selected=true]", text: "Note"
    key "Enter"
    assert_current_path tenant_records_path(@project, "notes")
    assert_no_selector "dialog[aria-label='Command palette'][open]"

    shortcut
    type "alph"
    assert_selector "[role=option]", text: "##{@record.id} · Alpha"
    assert_selector "[role=option][aria-selected=true]", text: "##{@record.id} · Alpha"
    key "Enter"
    assert_current_path tenant_record_path(@project, "notes", @record.id)

    visit tenant_records_path(@project, "notes")
    shortcut
    type "new"
    assert_selector "[role=group] [role=option]", text: "New"
    key "Enter"
    assert_current_path new_tenant_record_path(@project, "notes")
  end

  test "the arrows move through the rows and the palette gives the focus back when it closes" do
    sign_in_tenant
    visit tenant_project_path(@project)

    page.execute_script("arguments[0].focus(); arguments[0].click()", find(:link_or_button, "Search or go to…"))
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_selector "[role=option][aria-selected=true]", text: "Home"
    key "ArrowDown"
    assert_selector "[role=option][aria-selected=true]", text: "Projects"
    key "ArrowUp"
    key "ArrowUp"
    assert_selector "[role=option][aria-selected=true]", text: "Account"

    type "zzzz"
    assert_selector "dialog[open] p", text: "Nothing found"

    page.execute_script("document.querySelector('dialog[open]').close()")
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
    type "note"
    assert_selector "dialog[open] p", text: "Nothing found"
    type "alpha"
    assert_selector "dialog[open] p", text: "Nothing found"
    assert_no_selector "dialog[open] [role=option]"
  end

  test "on a narrow screen the drawer opens it and going somewhere closes everything" do
    sign_in_tenant
    page.current_window.resize_to(375, 800)
    visit tenant_project_path(@project)

    click_in_page "button[aria-label='Open navigation']"
    assert_selector "dialog[open]"
    click_in_page "dialog[open] button[aria-label='Search or go to…']"
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=, 375

    type "note"
    key "Enter"
    assert_current_path tenant_records_path(@project, "notes")
    assert_no_selector "dialog[open]"
  end

  private

  # Headless Chrome sometimes drops the keys and clicks it is sent (the other system tests press
  # through JS for the same reason, and a session can lose its input for a whole test), so what the
  # palette listens to goes to the page as the events themselves: Ctrl+K on the window, and the
  # typing, Enter and arrows on the focused element.
  def shortcut
    page.execute_script("window.dispatchEvent(new KeyboardEvent('keydown', { key: 'k', ctrlKey: true, bubbles: true, cancelable: true }))")
  end

  def key(name)
    page.execute_script("(document.activeElement || document.body).dispatchEvent(new KeyboardEvent('keydown', { key: arguments[0], bubbles: true, cancelable: true }))", name)
  end

  def type(text)
    page.execute_script("const field = document.activeElement; field.value = arguments[0]; field.dispatchEvent(new Event('input', { bubbles: true }))", text)
  end

  def click_in_page(selector)
    page.execute_script("document.querySelector(arguments[0]).click()", selector)
  end

  def focused
    page.driver.browser.switch_to.active_element
  end
end
