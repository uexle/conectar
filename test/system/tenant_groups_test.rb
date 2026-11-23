require "application_system_test_case"

class TenantGroupsTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @group, @person = Tenancy::Record.with_tenant("acme") do
      group = Organizations::Group.create!(name: "Design")
      person = Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-group@example.com", password: "password")
      [ group, person ]
    end
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "creating a group leaves the list and panel interactive" do
    create_group_and_continue
  end

  test "creating a group and returning to the list on mobile" do
    page.current_window.resize_to(390, 844)
    create_group_and_continue
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "opening a card and adding a member from the combobox" do
    sign_in_tenant
    visit tenant_groups_path
    assert_current_path tenant_groups_path
    loading_panel { activate "Design" }
    assert_selector "#record_panel h2", text: "Design"

    within "#record_panel" do
      type_js find("input#group-#{@group.id}-member-ids"), "Ada"
      assert_selector "[role=option]", text: "Ada Lovelace"
      option = find("[role=option]", text: "Ada Lovelace")
      option.synchronize { option.execute_script("this.click()") }
      assert_text "Ada Lovelace"
    end
    assert_selector "li[data-record-id='#{@group.id}']", text: "Ada"
  end

  private
  def create_group_and_continue
    sign_in_tenant
    visit tenant_groups_path
    press "New group"
    within "dialog[open]" do
      # Exercise the server's 422 as well as the successful redirect.
      page.execute_script("arguments[0].noValidate = true", find("form"))
    end
    submit_form "Create group"
    assert_selector "#new-group button[aria-haspopup=dialog][aria-expanded=true]"
    within "dialog[open]" do
      assert_selector "input[aria-invalid=true]"
      fill_labeled "Name", with: "Research"
    end
    submit_open_dialog "Create group"
    assert_selector "#record_panel h2", text: "Research"
    press "Close panel"
    assert_no_selector "#record_panel h2"
    press "New group"
    assert_selector "dialog[open]", text: "New group"
    within "dialog[open]" do
      press "Cancel"
    end
    assert_no_selector "dialog[open]"
    press "Research"
    assert_selector "#record_panel h2", text: "Research"
  end
end
