require "application_system_test_case"

class SchemaModelingTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    @previous_adapter = ActiveJob::Base.queue_adapter
    provision_organization(platform_users(:one), "acme")
    ActiveJob::Base.queue_adapter = :inline
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    ActiveJob::Base.queue_adapter = @previous_adapter
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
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
      assert_no_field "Identifier"
      fill_in "Name", with: "Anotação"
      click_on "Create"
    end

    click_on "Open"
    assert_no_field "Identifier"
    assert_text(/anotacao_[a-z0-9]{6}/)
    assert_text "ID"
    assert_text "Created at"
    assert_text "Updated at"
    assert_text "Record lists and forms are not here yet"
    assert_text "Draft"

    find("#add-schema-attribute").click
    assert_selector "dialog[open]"
    within "dialog[open]" do
      fill_in "Name", with: "Title"
      click_on "Add attribute"
    end

    assert_text "Title"
    assert_text "Draft"
    click_on "Publish"

    assert_text "Published"
    assert_text "Title"
    assert_no_text "Unpublished changes"
  end
end
