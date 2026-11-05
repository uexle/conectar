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

  test "opening a card and adding a member from the combobox" do
    sign_in_tenant
    visit tenant_groups_path
    assert_current_path tenant_groups_path
    click_link "Design"
    assert_selector "#record_panel h2", text: "Design"

    within "#record_panel" do
      find("input#group-#{@group.id}-member-ids").send_keys("Ada")
      assert_selector "[role=option]", text: "Ada Lovelace"
      find("[role=option]", text: "Ada Lovelace").click
      assert_text "Ada Lovelace"
    end
    assert_selector "li[data-record-id='#{@group.id}']", text: "Ada"
  end
end
