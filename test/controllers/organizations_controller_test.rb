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
    assert_select "form[action=?]", organization_path
  end

  test "subscribes to the organization's provisioning stream only once it exists" do
    sign_in_as platform_users(:one)
    get organization_url

    assert_select "turbo-cable-stream-source", false

    organization = Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")
    get organization_url

    signed = Turbo::StreamsChannel.signed_stream_name([ organization, :provisioning ])
    assert_select "turbo-cable-stream-source[channel=OrganizationProvisioningChannel][signed-stream-name=?]", signed, count: 1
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
  end

  test "a user without a password creates the environment when the code login is available" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    sign_in_as user

    assert_enqueued_with(job: Platform::ProvisionTenantJob) do
      post organization_url, params: { platform_organization: { name: "Acme", slug: "acme" } }
    end

    assert_redirected_to organization_url
  end

  test "a user without a password cannot create the environment without mail" do
    user = Platform::User.create!(first_name: "Ada", last_name: "Lovelace", email: "nopass@example.com")
    sign_in_as user

    with_mail_unconfigured do
      get organization_url
      assert_select "form[action=?]", organization_path, false
      assert_select "#organization-password-required", /Set a password/

      assert_no_enqueued_jobs only: Platform::ProvisionTenantJob do
        post organization_url, params: { platform_organization: { name: "Acme", slug: "acme" } }
      end
      assert_response :unprocessable_entity
      assert_select "[data-flash=alert]", /Set a password/
    end
    assert_nil user.reload.organization
  end

  test "a user with a password creates the environment without mail" do
    sign_in_as platform_users(:one)

    with_mail_unconfigured do
      assert_enqueued_with(job: Platform::ProvisionTenantJob) do
        post organization_url, params: { platform_organization: { name: "Acme", slug: "acme" } }
      end
    end
  end

  test "cancels a requested organization" do
    sign_in_as platform_users(:one)
    Platform::Organization.register(platform_user: platform_users(:one), name: "Acme", slug: "acme")

    post cancel_organization_url

    assert_redirected_to organization_url
    assert platform_users(:one).reload.organization.canceling?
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
    assert_select "form[action=?]", organization_path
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
    assert_select "a[href=?][target=_blank]", "http://acme.conectar.localhost", text: "Open"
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
    assert_select "a[href=?][target=_blank]", "https://acme.conectar.localhost", text: "Open"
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
