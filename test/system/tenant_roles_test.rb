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
    assert_current_path %r{\A/roles/\d+\z}
  end

  test "a profile fills the boxes, the preview follows them, and saving keeps them" do
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.create!(name: "Clerk") }
    sign_in_tenant
    visit tenant_role_path(id: role.id)
    assert_text "No changes"

    within "section[data-card='#{@project_identifier}']" do
      find("label", text: "Edits their own").click
      assert_field "permissions[#{@project_identifier}][notes][actions][]", checked: true, visible: :all, count: 4
    end
    assert_text "1 change"
    assert_selector "#access_preview", text: /#{Regexp.escape(@project_name)}/
    assert_selector "#access_preview p", text: /their own/i

    submit_form "Save"
    assert_selector "section[data-card='#{@project_identifier}'][data-profile=own]"
    Tenancy::Record.with_tenant("acme") do
      assert role.reload.permissions.exists?(project: @project_identifier, resource: "notes", action: "manage", scope: "own")
    end

    visit tenant_roles_path(record: role.id)
    within "#record_panel" do
      assert_selector "h2", text: "Clerk"
      assert_no_selector "input"
      assert_text(/their own/i)
    end
  end
end
