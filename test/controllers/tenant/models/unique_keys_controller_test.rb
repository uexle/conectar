require "test_helper"

class Tenant::Models::UniqueKeysControllerTest < ActionDispatch::IntegrationTest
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

  test "lists the keys and creates, edits and removes a draft key in the inspector" do
    sign_in_tenant
    project, model, company, code, note = draft_model

    get tenant_model_url(project, model, host: tenant_host)
    assert_response :success
    assert_select "#unique-keys h2", text: /Unique keys/
    assert_select "#unique-keys p", text: /Records cannot repeat the same combination/

    get tenant_model_url(project, model, key: "new", host: tenant_host)
    assert_select "section[data-mode=key] form[action=?][method=post]", tenant_model_unique_keys_path(project, model) do
      assert_select "input[type=checkbox][name='organizations_model_unique_key[attribute_ids][]']", count: 3
      assert_select "input[type=hidden][name='organizations_model_unique_key[attribute_ids][]'][value='']"
    end

    post tenant_model_unique_keys_url(project, model, host: tenant_host),
      params: { organizations_model_unique_key: { attribute_ids: [ "", company.id, code.id ] } }
    key = Tenancy::Record.with_tenant("acme") { model.unique_keys.sole }
    assert_redirected_to tenant_model_url(project, model, key: key.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_equal [ company.id, code.id ], key.attribute_ids }

    follow_redirect!
    assert_select "#unique-keys a[aria-current=page]", text: /Company \+ Code\s+Pending publication/
    assert_select "section[data-mode=key] input[type=checkbox][checked]", count: 2

    patch tenant_model_unique_key_url(project, model, key, host: tenant_host),
      params: { organizations_model_unique_key: { attribute_ids: [ "", code.id, note.id ] } }
    assert_redirected_to tenant_model_url(project, model, key: key.id, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_equal [ code.id, note.id ], key.reload.attribute_ids }

    delete tenant_model_unique_key_url(project, model, key, host: tenant_host)
    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert_equal 0, model.unique_keys.count }
  end

  test "shows the new key again with the picked attributes when it is invalid" do
    sign_in_tenant
    project, model, company, = draft_model

    post tenant_model_unique_keys_url(project, model, host: tenant_host),
      params: { organizations_model_unique_key: { attribute_ids: [ company.id ] } }

    assert_response :unprocessable_entity
    assert_select "section[data-mode=key][data-selected=new]"
    assert_select "input[type=checkbox][value='#{company.id}'][checked]"
    assert_select "[role=alert] li", text: "Pick at least 2 attributes."
  end

  test "an applied key can only be removed, and the removal waits for the publication" do
    sign_in_tenant
    project, model, company, code = draft_model
    key = Tenancy::Record.with_tenant("acme") do
      created = model.unique_keys.create!(attribute_ids: [ company.id, code.id ])
      assert model.publish_later
      model.apply_publication!
      created
    end

    get tenant_model_url(project, model, key: key.id, host: tenant_host)
    assert_select "#unique-keys a", text: /Applied/
    assert_select "section[data-mode=key]" do
      assert_select "input[type=checkbox][disabled]", count: 3
      assert_select "button[form=field-inspector-form]", false
      assert_select "form[action='#{tenant_model_unique_key_path(project, model, key)}'] input[name=_method][value=delete]", count: 1
    end

    delete tenant_model_unique_key_url(project, model, key, host: tenant_host)
    assert_redirected_to tenant_model_url(project, model, host: tenant_host)
    Tenancy::Record.with_tenant("acme") { assert key.reload.removal_pending? }

    follow_redirect!
    assert_select "#unique-keys a", text: /Removal pending publication/
    assert_select "#publication-review-panel li", text: "Remove the unique key Company + Code"
  end

  test "forbids a member without schema permission" do
    project, model, company, code = draft_model
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    post tenant_login_url(host: tenant_host), params: { email: "member@example.com", password: "password" }

    assert_no_difference -> { Tenancy::Record.with_tenant("acme") { Organizations::ModelUniqueKey.count } } do
      post tenant_model_unique_keys_url(project, model, host: tenant_host),
        params: { organizations_model_unique_key: { attribute_ids: [ company.id, code.id ] } }
    end
    assert_response :forbidden
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: { email: platform_users(:one).email, password: "password" }
  end

  def draft_model
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Ledger", identifier: "ledgers")
      [ project, model, *%w[ Company Code Note ].map { |name| model.model_attributes.create!(name:, kind: "text") } ]
    end
  end
end
