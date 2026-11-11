require "application_system_test_case"

class AccountCredentialsTest < ApplicationSystemTestCase
  setup do
    @previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :inline
  end

  teardown { ActiveJob::Base.queue_adapter = @previous_adapter }

  # The account never had a password: it enters by email code, which also counts as a fresh proof
  # of identity for defining the first password.
  test "an account without a password defines one, logs out and logs in with it" do
    Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada@example.com", email_verified_at: Time.current)
    visit login_path
    sign_in_with_email_code "ada@example.com"
    assert_current_path dashboard_path

    visit account_path
    within("#account-security") { assert_text "Set password" }
    assert_no_field "Current password"

    fill_labeled "New password", with: "a-new-password"
    fill_labeled "Confirm password", with: "a-new-password"
    submit_form "Set password"
    assert_text "Account updated"
    assert_field "Current password"
    assert_button "Change password"

    find("aside button[aria-haspopup=menu]", text: "Ada Lovelace").click
    activate_nav "Log out"
    assert_current_path login_path

    visit login_path
    fill_labeled "Email", with: "ada@example.com"
    fill_labeled "Password", with: "a-new-password"
    activate "Log in"
    assert_current_path dashboard_path
  end
end

class AccountDensityTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "the density chosen in Account is the height of the grid's rows" do
    project = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      Organizations::Model::Entry.for(model).create!(title: "First")
      project
    end
    sign_in_tenant
    row_height = -> { evaluate_script("document.querySelector('tbody tr').getBoundingClientRect().height").round }

    visit tenant_records_path(project, "notes")
    assert_selector "tbody tr", text: "First"
    assert_equal 36, row_height.call

    visit tenant_account_path
    # A native click right after the visit can be lost (docs/reference/testing.md): the radio stays on Standard.
    within("#account-preferences") { page.execute_script("arguments[0].click()", find("label", text: "Compact")) }
    assert_text "Account updated"
    assert_selector "#account-preferences label:has(input:checked)", text: "Compact"

    visit tenant_records_path(project, "notes")
    assert_selector "tbody tr", text: "First"
    assert_equal 32, row_height.call
  end
end
