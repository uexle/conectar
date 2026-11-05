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

    assert_link "Edit", href: edit_tenant_role_path(id: role.id, from: "show")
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
end
