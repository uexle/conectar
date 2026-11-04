require "test_helper"

class Tenant::Models::AttributeOrdersControllerTest < ActionDispatch::IntegrationTest
  include ApiTestHelper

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

  test "saves the new order of the fields without publishing; the API and the grid follow it" do
    sign_in_tenant
    project, model, title, code = published_model

    assert_no_enqueued_jobs only: Organizations::PublishModelJob do
      patch tenant_model_attribute_order_url(project, model, host: tenant_host), params: { attribute_ids: [ code.id, title.id ] }, as: :json
    end

    assert_response :no_content
    Tenancy::Record.with_tenant("acme") do
      assert_equal [ code.id, title.id ], model.reload.model_attributes.map(&:id)
      assert model.publication_published?
      assert_not model.unpublished_changes?
    end

    get "/api/projects/#{project.identifier}", headers: bearer_header(issue_token(platform_users(:one).email)), as: :json
    discovered = response.parsed_body["data"]["models"].find { |entry| entry["identifier"] == "customers" }
    assert_equal %w[ code title ], discovered["attributes"].map { |attribute| attribute["identifier"] }

    Tenancy::Record.with_tenant("acme") { Organizations::Model::Entry.for(model.reload).create!(title: "T", code: "C") }
    get tenant_records_url(project, "customers", host: tenant_host)
    assert_equal %w[ id code title ], css_select("table thead th[data-column]").map { |th| th["data-column"] }
  end

  test "refuses a list that is not every field of the model once and changes nothing" do
    sign_in_tenant
    project, model, title, code = published_model
    foreign = Tenancy::Record.with_tenant("acme") { project.models.create!(name: "Other").model_attributes.create!(name: "Name", kind: "text") }

    [ [ title.id ], [ title.id, title.id ], [ title.id, code.id, foreign.id ], [ code.id, foreign.id ] ].each do |ids|
      patch tenant_model_attribute_order_url(project, model, host: tenant_host), params: { attribute_ids: ids }, as: :json
      assert_response :unprocessable_entity
      assert_equal [ "Send every field of this table once, in the new order." ], response.parsed_body["errors"]
    end
    Tenancy::Record.with_tenant("acme") { assert_equal [ title.id, code.id ], model.reload.model_attributes.map(&:id) }
  end

  test "forbids a member who may only read the schema" do
    project, model, title, code = published_model
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Reader")
      role.permissions.create!(project: project.identifier, resource: "schema", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Readers")
      group.group_roles.create!(role:)
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "reader@example.com", password: "password", skip_default_group: true)
        .memberships.create!(group:)
    end
    post tenant_login_url(host: tenant_host), params: { email: "reader@example.com", password: "password" }

    patch tenant_model_attribute_order_url(project, model, host: tenant_host), params: { attribute_ids: [ code.id, title.id ] }, as: :json

    assert_response :forbidden
    Tenancy::Record.with_tenant("acme") { assert_equal [ title.id, code.id ], model.reload.model_attributes.map(&:id) }
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def published_model
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Customer", identifier: "customers")
      title = model.model_attributes.create!(name: "Title", kind: "text")
      code = model.model_attributes.create!(name: "Code", kind: "text")
      assert model.publish_later
      model.apply_publication!
      [ project, model.reload, title, code ]
    end
  end
end
