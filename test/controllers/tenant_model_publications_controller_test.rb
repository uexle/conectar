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
