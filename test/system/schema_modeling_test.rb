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

    within("main") { click_on "Models" }
    open_listing_new
    within "dialog[open]" do
      assert_no_field "Identifier"
      fill_in "Name", with: "Anotação"
      click_on "Create"
    end

    open_listed_model "Anotação"
    assert_no_field "Identifier"
    assert_text(/anotacao_[a-z0-9]{6}/)
    assert_text "ID"
    assert_text "Created at"
    assert_text "Updated at"
    assert_text "Draft"

    click_on "Add attribute"
    assert_selector "dialog[open]"
    within "dialog[open]" do
      fill_in "Name", with: "Title"
      click_button "Add attribute"
    end
    assert_no_selector "dialog[open]"

    assert_text "Title"
    assert_text "Draft"
    click_on "Publish"

    assert_text "Published"
    assert_text "Title"
    assert_no_text "Unpublished changes"
  end

  test "creating a many-to-many relation" do
    visit tenant_login_path
    fill_in "Email", with: platform_users(:one).email
    fill_in "Password", with: "password"
    click_on "Log in"

    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
    Tenancy::Record.with_tenant("acme") do
      project.models.create!(name: "Doctor", identifier: "doctors")
      project.models.create!(name: "Patient", identifier: "patients")
    end

    within("main") { click_on "Models" }
    open_listed_model "Doctor"
    click_on "Add attribute"
    assert_selector "dialog[open]"
    within "dialog[open]" do
      fill_in "Name", with: "Patients"
      select "Relation", from: "Type"
      select "Patient", from: "Related model"
      select "Many to many", from: "Relation"
      junction = find_field("Auxiliary model name", disabled: false)
      junction.set("Consulta")
      assert_equal "Consulta", junction.value
      click_button "Add attribute"
    end
    assert_no_selector "dialog[open]"

    assert_text "Consulta"
    visit tenant_models_url(project)
    open_listed_model "Consulta"
    click_on "Add attribute"
    assert_selector "dialog[open]"
    within "dialog[open]" do
      fill_in "Name", with: "Starts at"
      select "Date and time", from: "Type"
      click_button "Add attribute"
    end
    assert_no_selector "dialog[open]"

    visit tenant_models_url(project)
    open_listed_model "Doctor"
    click_on "Publish"
    assert_text "Published"

    visit tenant_models_url(project)
    open_listed_model "Consulta"
    assert_text "Published"
    assert_text "Starts at"
  end

  private
  def open_listed_model(name)
    href = within("tr", text: name) { find(:link, "Open")[:href] }
    visit href
    assert_button "Add attribute"
  end
end
