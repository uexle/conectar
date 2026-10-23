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
    sign_in_tenant
    activate "Models"
    open_listing_new
    within "dialog[open]" do
      assert_no_field "Identifier"
      fill_labeled "Name", with: "Anotação"
    end
    submit_open_dialog "Create"

    open_listed_model "Anotação"
    assert_no_field "Identifier"
    assert_text(/anotacao_[a-z0-9]{6}/)
    assert_text "ID"
    assert_text "Created at"
    assert_text "Updated at"
    assert_text "Draft"

    open_dialog "Add attribute"
    within "dialog[open]" do
      fill_labeled "Name", with: "Title"
    end
    submit_open_dialog "Add attribute"

    assert_text "Title"
    assert_text "Draft"
    assert_text "Pending changes"
    assert_text "Create the table with 1 field"
    activate "Publish"
    assert_text "Published"
    assert_text "Title"
    assert_no_text "Unpublished changes"
    assert_no_text "Pending changes"
  end

  test "creating a many-to-many relation" do
    sign_in_tenant
    project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
    Tenancy::Record.with_tenant("acme") do
      project.models.create!(name: "Doctor", identifier: "doctors")
      project.models.create!(name: "Patient", identifier: "patients")
    end

    activate "Models"
    open_listed_model "Doctor"
    open_dialog "Add attribute"
    within "dialog[open]" do
      fill_labeled "Name", with: "Patients"
      select "Relation", from: "Type"
      select "Patient", from: "Related model"
      select "Many to many", from: "Relation"
      assert_field "Auxiliary model name", disabled: false
      fill_labeled "Auxiliary model name", with: "Consulta"
    end
    submit_open_dialog "Add attribute"

    assert_text "Consulta"
    visit tenant_models_url(project)
    open_listed_model "Consulta"
    open_dialog "Add attribute"
    within "dialog[open]" do
      fill_labeled "Name", with: "Starts at"
      select "Date and time", from: "Type"
    end
    submit_open_dialog "Add attribute"

    visit tenant_models_url(project)
    open_listed_model "Doctor"
    activate "Publish"
    assert_text "Published"

    visit tenant_models_url(project)
    open_listed_model "Consulta"
    assert_text "Published"
    assert_text "Starts at"
  end

  private
  # Row click uses Turbo.visit from Stimulus; on CI that sometimes stays on the
  # listing frame. Visit the show URL directly (same contract as the row).
  def open_listed_model(name)
    row = find("tr[aria-label='Open']", text: name)
    visit row["data-listing-row-url-value"]
    assert_button "Add attribute"
  end
end
