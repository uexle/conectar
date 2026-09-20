require "test_helper"

class OrganizationsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  teardown { destroy_tenant "acme" }

  test "requires authentication" do
    get organization_url

    assert_redirected_to login_url
  end

  test "shows the create form when nothing was requested" do
    sign_in_as platform_users(:one)
    get organization_url

    assert_response :success
    assert_select "h2", text: "Create your environment"
    assert_select "ul.steps li", text: "Not requested"
    assert_select "form[action=?]", organization_path
    assert_select ".join button[type=submit]", text: /Create environment/
    assert_select "[data-organization-url-target=preview]"
  end

  test "creates a requested organization and enqueues provision" do
    sign_in_as platform_users(:one)

    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      post organization_url, params: {
        platform_organization: { name: "Acme", slug: "acme" }
      }
    end

    assert_redirected_to organization_url
    assert platform_users(:one).reload.organization.requested?

    follow_redirect!
    assert_select "ul.steps li.step-success", count: 2
    assert_select "form[action=?]", cancel_organization_path
    assert_select "form[action=?]", organization_path, false
  end

  test "cancels a requested organization" do
    sign_in_as platform_users(:one)
    Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")

    post cancel_organization_url

    assert_redirected_to organization_url
    assert platform_users(:one).reload.organization.canceling?
    follow_redirect!
    assert_select "ul.steps li", text: "Canceling"
    assert_select "ul.steps li.step-warning", count: 3
    assert_select "form[action=?]", cancel_organization_path, false
  end

  test "shows a retry clock after cancel" do
    sign_in_as platform_users(:one)
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "canceled", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)

    get organization_url

    assert_response :success
    assert_select "ul.steps li.step-warning", count: 4
    assert_select "[data-organization-status-target=clock]"
    assert_select "form[action=?]", organization_path, false
  end

  test "rejects a reserved slug" do
    sign_in_as platform_users(:one)

    assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
      post organization_url, params: {
        platform_organization: { name: "Admin", slug: "admin" }
      }
    end

    assert_response :unprocessable_entity
    assert_nil platform_users(:one).reload.organization
    assert_select "[data-flash=alert]", /Slug is reserved/
  end

  test "rejects a slug already used by another organization" do
    sign_in_as platform_users(:one)
    Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
    sign_out
    sign_in_as platform_users(:two)

    assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
      post organization_url, params: {
        platform_organization: { name: "Acme Two", slug: "acme" }
      }
    end

    assert_response :unprocessable_entity
    assert_nil platform_users(:two).reload.organization
    assert_select "[data-flash=alert]", /Slug is already taken/
  end

  test "rejects a taken slug in Portuguese" do
    sign_in_as platform_users(:one)
    Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
    sign_out
    sign_in_as platform_users(:two)

    post organization_url, headers: { "Accept-Language" => "pt-BR" }, params: {
      platform_organization: { name: "Acme Two", slug: "acme" }
    }

    assert_response :unprocessable_entity
    assert_select "[data-flash=alert]", /Slug já está em uso/
  end

  test "rejects a second organization while one is in flight" do
    sign_in_as platform_users(:one)
    Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")

    assert_no_difference "Platform::Organization.count" do
      post organization_url, params: {
        platform_organization: { name: "Beta", slug: "beta" }
      }
    end

    assert_redirected_to organization_url
    assert_equal "acme", platform_users(:one).reload.organization.slug
  end

  test "shows a retry timer after a failed creation" do
    sign_in_as platform_users(:one)
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    freeze_time do
      organization.update!(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)

      get organization_url

      assert_response :success
      assert_select "ul.steps li.step-error", count: 4
      assert_select "[data-organization-status-target=clock]", text: "01:00:00"
      assert_select "form[action=?] input[name=?]", organization_path, "platform_organization[name]", false
    end
  end

  test "shows the form again after the retry wait" do
    sign_in_as platform_users(:one)
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    travel Platform::Organization::RETRY_AFTER + 1.second

    get organization_url

    assert_response :success
    assert_select "h2", text: "Create your environment"
    assert_select "p", text: "You can try again."
    assert_select "input[name=?][value=?]", "platform_organization[name]", "Acme"
    assert_select "input[name=?][value=?]", "platform_organization[slug]", "acme"
  end

  test "hides cancel after processing starts" do
    sign_in_as platform_users(:one)
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "processing")

    get organization_url

    assert_response :success
    assert_select "ul.steps li.step-success", count: 3
    assert_select "form[action=?]", cancel_organization_path, false
  end

  test "shows the environment after a successful provision" do
    sign_in_as platform_users(:one)
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "success")

    get organization_url

    assert_response :success
    assert_select "#organization-environment h2", text: "Environment"
    assert_select "ul.steps li.step-success", count: 4
    assert_select "#organization-environment .join .input", text: "http://acme.conectar.localhost"
    assert_select "#organization-environment .join .input button[aria-label=?]:first-child", "Copy URL"
    assert_select "#organization-environment a[href=?][target=_blank]", "http://acme.conectar.localhost", text: "Open"
    assert_select "form[action=?]", organization_path, false
  end

  test "shows an https environment url on an ssl request" do
    https!
    sign_in_as platform_users(:one)
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "success")

    get organization_url

    assert_response :success
    assert_select "#organization-environment a[href=?][target=_blank]", "https://acme.conectar.localhost", text: "Open"
  end

  test "rejects a reserved slug on retry without dropping the organization" do
    sign_in_as platform_users(:one)
    organization = Platform::Organization.register(
      platform_user: platform_users(:one),
      name: "Acme",
      slug: "acme"
    )
    organization.update!(status: "error", retry_available_at: Platform::Organization::RETRY_AFTER.from_now)
    travel Platform::Organization::RETRY_AFTER + 1.second

    post organization_url, params: {
      platform_organization: { name: "Admin", slug: "admin" }
    }

    assert_response :unprocessable_entity
    organization.reload
    assert organization.errored?
    assert_equal "acme", organization.slug
  end

  test "does not serve the organization on a tenant host" do
    sign_in_as platform_users(:one)
    get "http://acme.conectar.localhost/dashboard/organization"

    assert_response :not_found
  end
end
