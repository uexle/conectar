require "application_system_test_case"

class ProjectDirectoryTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "create rename navigate and remove a project through the directory" do
    sign_in_tenant
    visit tenant_projects_path
    activate "New project"
    within "dialog[open]" do
      fill_labeled "Name", with: "   "
    end
    within("dialog[open]") { press "Create project" }
    assert_selector "dialog[open] [aria-invalid=true]"
    within "dialog[open]" do
      fill_labeled "Name", with: "Shop"
    end
    submit_open_dialog "Create project"
    assert_selector "#record_panel h2", text: "Shop"
    within("#record_panel") { press "Edit" }
    within("dialog[open]") { fill_labeled "Name", with: "" }
    within("dialog[open]") { press "Save" }
    assert_selector "dialog[open] [aria-invalid=true]"
    within("dialog[open]") { fill_labeled "Name", with: "Store" }
    submit_open_dialog "Save"
    assert_selector "#record_panel h2", text: "Store"
    find("#record_panel h2").send_keys(:arrow_up)
    assert_selector "#record_panel h2", text: "Acme"
    find("#record_panel h2").send_keys(:arrow_down)
    assert_selector "#record_panel h2", text: "Store"
    within("#record_panel") { press "Open in its own page" }
    assert_selector "main h2", text: "Store"
    find("#delete-project [data-action='ui--dialog#open']").click
    assert_selector "#delete-project dialog[open]"
    within "dialog[open]" do
      fill_labeled "Enter Store to confirm", with: "Store"
    end
    submit_open_dialog "Delete project"
    assert_no_selector "article", text: "Store"
    assert_selector "article", text: "Acme"
  end
  test "staff reads organization state and audit in the side panel" do
    Capybara.app_host = "http://admin.conectar.localhost"
    self.default_url_options = { host: "admin.conectar.localhost" }
    visit staff_login_path
    fill_labeled "Email", with: platform_users(:staff).email
    fill_labeled "Password", with: "password"
    activate "Log in"
    assert_no_field "Email"
    assert_no_current_path staff_login_path
    visit staff_organizations_path
    activate "Acme"
    assert_selector "#record_panel h2", text: "Acme"
    assert_selector "#record_panel", text: "Test"
    assert_selector "#audit-timeline"
    within("#record_panel") { press "Open in its own page" }
    assert_selector "main h2", text: "Acme"
    visit staff_organizations_path(tab: "error")
    assert_text "No organizations in this state."
  end
end
