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
    within("dialog[open]") { activate "Create project" }
    assert_selector "dialog[open] [aria-invalid=true]"
    within "dialog[open]" do
      fill_labeled "Name", with: "Shop"
    end
    submit_open_dialog "Create project"
    assert_selector "#record_panel h2", text: "Shop"
    within "#record_panel" do
      fill_labeled "Name", with: "Store"
      activate "Save name"
    end
    assert_selector "#record_panel h2", text: "Store"
    find("#record_panel h2").send_keys(:arrow_up)
    assert_selector "#record_panel h2", text: "Acme"
    find("#record_panel h2").send_keys(:arrow_down)
    assert_selector "#record_panel h2", text: "Store"
    within("#record_panel") { activate "Open in its own page" }
    assert_selector "main h2", text: "Store"
    activate "Delete project"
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
    visit staff_organizations_path
    activate "Acme"
    assert_selector "#record_panel h2", text: "Acme"
    assert_selector "#record_panel", text: "Test"
    assert_selector "#audit-timeline"
    within("#record_panel") { activate "Open in its own page" }
    assert_selector "main h2", text: "Acme"
    visit staff_organizations_path(tab: "error")
    assert_text "No organizations in this state."
  end
end
