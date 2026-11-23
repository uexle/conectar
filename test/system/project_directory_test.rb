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
    native_keys "n"
    assert_selector "#new-project-dialog[open]"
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
    native_keys "e"
    assert_selector "#edit-project-dialog[open]"
    within("dialog[open]") { fill_labeled "Name", with: "" }
    within("dialog[open]") { press "Save" }
    assert_selector "dialog[open] [aria-invalid=true]"
    within("dialog[open]") { fill_labeled "Name", with: "Store" }
    shortcut "Enter", ctrlKey: true
    assert_selector "#record_panel h2", text: "Store"
    loading_panel { panel_key "ArrowUp" }
    assert_selector "#record_panel h2", text: "Acme"
    loading_panel { panel_key "ArrowDown" }
    assert_selector "#record_panel h2", text: "Store"
    within("#record_panel") { activate_nav "Open" }
    # The panel sits inside main and also says "Store": wait for the visit to replace the page.
    assert_no_selector "#record_panel"
    assert_selector "main h2", text: "Store"
    native_keys "e"
    within("#edit-project-dialog[open]") { fill_labeled "Name", with: "Discarded" }
    native_keys :escape
    assert_no_selector "#edit-project-dialog[open]"
    assert_selector "main h2", text: "Store"
    native_keys "e"
    within("#edit-project-dialog[open]") { fill_labeled "Name", with: "New Store" }
    native_ctrl "s"
    assert_selector "main h2", text: "New Store", exact_text: true
    page.execute_script("arguments[0].click()", find("#delete-project [data-action='ui--dialog#open']"))
    assert_selector "#delete-project dialog[open]"
    within "dialog[open]" do
      fill_labeled "Enter New Store to confirm", with: "New Store"
    end
    submit_open_dialog "Delete project"
    assert_no_selector "li[data-record-id]", text: "New Store"
    assert_selector "li[data-record-id]", text: "Acme"
  end
  test "the project dialog submits once from its footer on the directory and the project page" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.first }
    project_page = tenant_project_show_path(id: project.id)

    [
      [ tenant_projects_path(record: project.id), "#record_panel", "s", "Saved from the panel" ],
      [ project_page, "main", "s", "Saved from the page" ],
      [ project_page, "main", :enter, "Saved with Enter" ]
    ].each do |path, surface, key, name|
      visit path
      native_keys "e"
      within "#edit-project-dialog[open]" do
        fill_labeled "Name", with: name
        native_keys :tab, :tab
        assert_selector "button[form=edit-project-form]:focus", text: "Save"
      end
      page.execute_script(<<~JS)
        window.projectSubmissions = 0
        document.addEventListener("submit", (event) => {
          if (event.target.id === "edit-project-form") window.projectSubmissions += 1
        }, true)
      JS

      native_ctrl key

      assert_equal 1, page.evaluate_script("window.projectSubmissions")
      assert_selector "#{surface} h2", exact_text: name
      assert_no_selector "#edit-project-dialog[open]"
    end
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
    within("#record_panel") { activate_nav "Open" }
    assert_selector "main h2", text: "Acme"
    visit staff_organizations_path(tab: "error")
    assert_text "No organizations in this state."
  end

  private

  # Native keys can fail to reach the page (docs/reference/testing.md): the arrow goes to the panel
  # title as the event itself, where the record panel listens on the document. A dispatched event
  # passes an inert page, so the top layer is checked first: no modal left behind by the dialog.
  def panel_key(name)
    assert_eventually("a modal dialog is still in the top layer") { page.evaluate_script("!document.querySelector(':modal')") }
    page.execute_script(
      "arguments[0].focus(); arguments[0].dispatchEvent(new KeyboardEvent('keydown', { key: arguments[1], bubbles: true, cancelable: true }))",
      find("#record_panel h2"), name
    )
  end
end
