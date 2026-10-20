require "test_helper"

class TenantModelPublicationsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    host! tenant_host
  end

  teardown do
    sign_out
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "enqueues publication" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Customer", identifier: "customers") }

    assert_enqueued_jobs 1, only: Organizations::PublishModelJob do
      post tenant_model_publication_url(project, model, host: tenant_host)
    end

    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert model.reload.publication_publishing? }
  end

  test "a blocked publication answers 422 with the count, enqueues nothing and the editor disables Publish" do
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      record.model_attributes.create!(name: "Title", kind: "text")
      record.publish_later
      record.apply_publication!
      %w[ Code Region ].each { |name| record.model_attributes.create!(name:, kind: "text").update_columns(required: true) }
      record.reload
    end

    assert_no_enqueued_jobs only: Organizations::PublishModelJob do
      post tenant_model_publication_url(project, model, host: tenant_host)
    end

    assert_response :unprocessable_content
    assert_select "[role=alert] li", text: "2 fields must be optional (Code and Region): a field added after publishing cannot be required."
    assert_select "#pending-changes li", text: "Add column Code"
    assert_select "#pending-changes li", text: "Add column Region"
    assert_select "form[action=?] button[disabled]", tenant_model_publication_path(project, model), text: "Publish"
    Tenancy::Record.with_tenant("acme") { assert_not model.reload.publication_publishing? }
  end

  test "organization B never sees the pending changes of organization A" do
    provision_organization(platform_users(:two), "beta")
    sign_in_tenant
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      record = project.models.create!(name: "Customer", identifier: "customers")
      record.model_attributes.create!(name: "Secret field", kind: "text")
      record
    end
    sign_out
    host! "beta.conectar.localhost"
    post tenant_login_url(host: "beta.conectar.localhost"), params: { email: platform_users(:two).email, password: "password" }

    get tenant_model_url(project, model, host: "beta.conectar.localhost")

    assert_response :not_found
  ensure
    destroy_tenant "beta"
  end

  test "forbids a member without schema update" do
    project = seeded_project
    model = Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
      project.models.create!(name: "Customer", identifier: "customers")
    end

    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }
    post tenant_model_publication_url(project, model, host: tenant_host)

    assert_response :forbidden
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def seeded_project
    Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
  end
end
