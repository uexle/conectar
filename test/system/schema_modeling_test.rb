require "application_system_test_case"

class SchemaModelingTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    @previous_adapter = ActiveJob::Base.queue_adapter
    provision_organization(platform_users(:one), "acme")
    ActiveJob::Base.queue_adapter = :inline
    Capybara.app_host = "http://acme.conectar.localhost"
  end

  teardown do
    ActiveJob::Base.queue_adapter = @previous_adapter
    Capybara.app_host = "http://conectar.localhost"
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "publishing a model" do
    visit tenant_login_path
    fill_in "Email", with: platform_users(:one).email
    fill_in "Password", with: "password"
    click_on "Log in"

    click_on "Models"
    click_on "New"
    within "dialog[open]" do
      fill_in "Name", with: "Customer"
      fill_in "Identifier", with: "customers"
      click_on "Create"
    end

    click_on "Open"
    click_on "Add attribute"
    within "dialog[open]" do
      fill_in "Name", with: "Title"
      fill_in "Identifier", with: "title"
      select "Text", from: "Type"
      click_on "Add attribute"
    end
    click_on "Publish"

    assert_text "Published"
    assert_text "title"
  end
end
