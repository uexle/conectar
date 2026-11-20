require "application_system_test_case"

class TenantRolesTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @project_name = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes", owned: true)
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      @project_identifier = project.identifier
      project.name
    end
  end

  teardown do
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "creating a role lands in its editor" do
    sign_in_tenant
    visit tenant_roles_path
    click_on "New role"
    within "dialog[open]" do
      fill_in "Name", with: "Clerk"
    end
    submit_open_dialog "Create role"
    assert_selector "input#role-name[value=Clerk]"
    assert_current_path %r{\A/roles/\d+/edit\z}
  end

  test "one card opens at a time, a profile fills the boxes, saving shows the role's page and discard returns to its sheet" do
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Clerk") }
    sign_in_tenant
    visit edit_tenant_role_path(id: role.id)
    assert_text "No changes"
    assert_selector "section[data-card='*general'][data-open=true]"

    project = "section[data-card='#{@project_identifier}']"
    within(project) { click_on "Give access" }
    assert_selector "#{project}[data-open=true]"
    assert_selector "section[data-card='*general'][data-open=false]"

    within project do
      find("label", text: "Edits their own").click
      assert_field "permissions[#{@project_identifier}][notes][actions][]", checked: true, visible: :all, count: 4
      find("input[name='permissions[#{@project_identifier}][notes][actions][]'][value=delete]").click
      assert_selector "input[name='profile[#{@project_identifier}]'][value=custom]:checked", visible: :all
      find("input[name='permissions[#{@project_identifier}][notes][actions][]'][value=delete]").click
      assert_selector "input[name='profile[#{@project_identifier}]'][value=own]:checked", visible: :all
    end
    assert_text "1 change"

    submit_form "Save"
    assert_current_path tenant_role_path(id: role.id)
    assert_selector "[data-access-summary] [aria-label='#{@project_name}']", text: /their own/i
    Tenancy::Record.with_tenant("acme") do
      assert role.reload.permissions.exists?(project: @project_identifier, resource: "notes", action: "manage", scope: "own")
    end

    # No Edit button on the page: the hidden action, pressed once by the keyboard (the page's own controller no longer does).
    assert_no_link "Edit"
    assert_selector "a[hidden][aria-keyshortcuts=E][href='#{edit_tenant_role_path(id: role.id, from: "show")}']", visible: :hidden
    page.execute_script("window.edits = 0; document.querySelector('a[aria-keyshortcuts=E]').addEventListener('click', () => window.edits++)")
    shortcut "e"
    assert_current_path edit_tenant_role_path(id: role.id, from: "show")
    assert_equal 1, evaluate_script("window.edits")
    visit edit_tenant_role_path(id: role.id)
    assert_selector "#{project}[data-profile=own][data-open=true]"
    click_on "Discard"
    assert_current_path tenant_roles_path(record: role.id)
    within "#record_panel" do
      assert_selector "h2", text: "Clerk"
      assert_no_selector "input[type=checkbox]"
      assert_text(/their own/i)
    end
  end

  test "at 390 px each row is toggles under its name, Which and the profile are bare selects, the open card goes to the top and saving keeps the choices" do
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Clerk") }
    sign_in_tenant
    page.current_window.resize_to(390, 844)
    visit edit_tenant_role_path(id: role.id)
    general = "section[data-card='*general']"
    project = "section[data-card='#{@project_identifier}']"
    assert_selector "[data-matrix-summary]", text: "No access in #{@project_name}."
    assert_no_selector "#{general} thead"
    name, save = evaluate_script("[document.getElementById('role-name'), [...document.querySelectorAll('#role-form > header button')].pop()].map(e => Math.round(e.getBoundingClientRect().top))")
    assert_in_delta name, save, 8, "Save sits on the name's line"
    assert_operator evaluate_script("document.querySelector('[data-permission-matrix-target=count]').getBoundingClientRect().width"), :<=, 1, "the count is for screen readers only"

    people = "#{general} tr[data-key=users]"
    assert_no_selector "#{people} select"
    toggle = find("#{people} label", text: "See")
    assert_equal 40, evaluate_script("Math.round(arguments[0].getBoundingClientRect().height)", toggle)
    page.execute_script("arguments[0].click()", toggle)
    assert_selector "#{people} label:has(input:checked)", text: "See"
    assert_selector "[data-badge-count]", text: "1"
    assert_selector "turbo-frame#role_summary mark", text: /people/i
    pick "#{people} select[aria-label='Which records of People']", "all"
    assert_selector "#{people} input[type=radio][value=all]:checked", visible: :all
    scope = find("#{people} select[aria-label='Which records of People']")
    page.execute_script("arguments[0].focus()", scope)
    page.driver.browser.action.send_keys(:tab).perform
    assert evaluate_script("document.activeElement.matches(arguments[0])", "#{people} input[type=checkbox][value=read]"),
      "Tab from Which records should reach the first toggle on the same row"
    assert_no_sideways_scroll

    page.execute_script("arguments[0].click()", find("#{project} button[data-opener]"))
    assert_selector "#{project}[data-open=true]"
    assert_equal [ @project_identifier, "*general", "*" ], card_order
    pick "#{project} select[data-profile-pick]", "own"
    assert_field "permissions[#{@project_identifier}][notes][actions][]", checked: true, visible: :all, count: 4
    assert_selector "#{project}[data-profile=own]"
    assert_no_sideways_scroll

    page.execute_script("arguments[0].click()", find("#{general} button[data-opener]"))
    assert_selector "#{general}[data-open=true]"
    assert_equal [ "*general", "*", @project_identifier ], card_order
    assert_text "2 changes"

    submit_form "Save"
    assert_current_path tenant_role_path(id: role.id)
    Tenancy::Record.with_tenant("acme") do
      assert role.reload.permissions.exists?(project: "*", resource: "users", action: "read", scope: "all")
      assert role.permissions.exists?(project: @project_identifier, resource: "notes", action: "manage", scope: "own")
    end

    visit edit_tenant_role_path(id: role.id)
    assert_selector "[data-matrix-summary]", text: /their own/i
    page.execute_script("arguments[0].click()", find("#{project} button[data-opener]"))
    assert_equal [ @project_identifier, "*general", "*" ], card_order
    page.current_window.resize_to(850, 900)
    assert_no_selector "#{project} thead"
    assert_equal [ @project_identifier, "*general", "*" ], card_order, "a matrix under 48rem keeps the rows"
    page.current_window.resize_to(1400, 1400)
    assert_selector "#{project} thead"
    assert_equal [ "*general", "*", @project_identifier ], card_order, "where the table fits the order is fixed"
  end

  private

  # A bare select of the narrow editor, as a person picks it: the value, then input and change.
  def pick(selector, value)
    page.execute_script("const s = arguments[0]; s.value = arguments[1]; s.dispatchEvent(new Event('input', { bubbles: true })); s.dispatchEvent(new Event('change', { bubbles: true }))",
      find(selector), value)
  end

  def card_order = evaluate_script("[...document.querySelectorAll('section[data-card]')].map(s => s.dataset.card)")

  def assert_no_sideways_scroll
    assert evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the page scrolls sideways"
  end
end
