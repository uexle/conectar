require "test_helper"

class ActiveStorage::Blobs::RedirectControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    sign_out
    destroy_tenant "acme", "other"
    Platform::Organization.delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.destroy_all
  end

  test "serves the file to a tenant session and refuses the disk hop after logout" do
    sign_in_tenant
    url = uploaded_url

    get url
    assert_response :redirect
    location = response.location
    assert_equal "private, no-store", response.headers["Cache-Control"]

    get location
    assert_response :success
    assert_equal "image/png", response.media_type
    assert response.body.start_with?("\x89PNG".b)

    sign_out
    get url
    assert_response :unauthorized
    get location
    assert_response :unauthorized
  end

  test "refuses a blob url without a credential" do
    url = uploaded_url

    get url

    assert_response :unauthorized
  end

  test "refuses basic credentials of an account without a password" do
    url = uploaded_url
    Tenancy::Record.with_tenant("acme") do
      user = Organizations::User.create!(first_name: "Nop", last_name: "Ass", email: "nopass@example.com")
      grant_api!(user, %w[ read ])
    end

    get url, headers: basic_header(platform_users(:one).email, "password")
    assert_response :redirect

    get url, headers: basic_header("nopass@example.com", "password")
    assert_response :unauthorized
  end

  test "refuses the api scheme the tenant settings turned off" do
    url = uploaded_url
    token = issue_token(platform_users(:one).email)
    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:access].update(jwt_enabled: false) }

    get url, headers: bearer_header(token)
    assert_response :unauthorized
    get url, headers: basic_header(platform_users(:one).email, "password")
    assert_response :redirect

    Tenancy::Record.with_tenant("acme") { assert Organizations::Setting[:access].update(jwt_enabled: true, basic_enabled: false) }
    get url, headers: basic_header(platform_users(:one).email, "password")
    assert_response :unauthorized
    get url, headers: bearer_header(token)
    assert_response :redirect
  end

  test "refuses the apex and the admin host" do
    url = uploaded_url

    get url.sub("acme.conectar.localhost", "conectar.localhost")
    assert_response :unauthorized

    get url.sub("acme.conectar.localhost", "admin.conectar.localhost")
    assert_response :unauthorized
  end

  test "refuses a platform session cookie on the tenant host" do
    url = uploaded_url
    sign_in_as platform_users(:one)

    get url

    assert_response :unauthorized
  end

  test "forbids a tenant session without read and hides another owner's file" do
    url = uploaded_url(owned: true)
    sign_in_tenant(email: "stranger@example.com")

    get url
    assert_response :forbidden

    sign_out
    sign_in_tenant(email: "member@example.com")
    get url
    assert_response :not_found
  end

  test "stops serving when the session or the permission goes away before the ttl" do
    sign_in_tenant
    url = uploaded_url
    get url
    assert_response :redirect

    sign_out
    get url
    assert_response :unauthorized

    sign_in_tenant
    Tenancy::Record.with_tenant("acme") { Organizations::User.order(:id).first.memberships.destroy_all }
    get url
    assert_response :forbidden
  end

  test "expires the blob url after ten minutes and accepts a fresh one" do
    sign_in_tenant
    url = uploaded_url

    travel 11.minutes do
      get url
      assert_response :not_found
    end

    get uploaded_url(identifier: "fresh")
    assert_response :redirect
  end

  test "does not serve an unattached blob" do
    sign_in_tenant
    url = Tenancy::Record.with_tenant("acme") do
      blob = ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new(mini_png), filename: "loose.png", content_type: "image/png"
      )
      rails_blob_url(blob, expires_in: Organizations::Model::Entry::FILE_URL_TTL, host: tenant_host)
    end

    get url

    assert_response :not_found
  end

  test "does not serve another tenant the file" do
    url = uploaded_url
    provision_organization(platform_users(:two), "other")
    post tenant_login_url(host: "other.conectar.localhost"), params: {
      email: platform_users(:two).email, password: "password"
    }

    get url.sub("acme.conectar.localhost", "other.conectar.localhost")

    assert_response :not_found
    assert_not response.body.start_with?("\x89PNG".b)
  ensure
    destroy_tenant "other"
  end

  test "refuses the file to another tenant's session cookie replayed here" do
    url = uploaded_url
    use_other_tenant_session_cookie

    get url

    assert_response :unauthorized
    assert_not response.body.start_with?("\x89PNG".b)
  end

  test "refuses the file when the session and the api credential disagree" do
    sign_in_tenant
    url = uploaded_url
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(
        first_name: "No", last_name: "Access", email: "stranger@example.com", password: "password"
      )
    end

    get url, headers: bearer_header(issue_token("stranger@example.com"))

    assert_response :forbidden
  end

  test "serves the file when the session and the api credential both can read" do
    sign_in_tenant
    url = uploaded_url

    get url, headers: bearer_header(issue_token(platform_users(:one).email))

    assert_response :redirect
    get response.location, headers: bearer_header(issue_token(platform_users(:one).email))
    assert_response :success
    assert_equal "image/png", response.media_type
  end

  test "proxies the bytes only for a reader and keeps the response private" do
    sign_in_tenant
    url = uploaded_proxy_url

    get url
    assert_response :success
    assert_equal "image/png", response.media_type
    assert_equal "private, no-store", response.headers["Cache-Control"]
    assert response.body.start_with?("\x89PNG".b)

    sign_out
    get url
    assert_response :unauthorized
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant(host: tenant_host, email: platform_users(:one).email)
    post tenant_login_url(host:), params: { email:, password: "password" }
  end

  def uploaded_url(owned: false, identifier: "assets")
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = publish_assets(project, identifier:, owned:)
      own_reader(model) if owned
      owner = Organizations::User.order(:id).first
      record = Organizations::Model::Entry.for(model).new
      record.owned_by_id = owner.id if owned
      record.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      record.save!
      rails_blob_url(record.photo, expires_in: Organizations::Model::Entry::FILE_URL_TTL, host: tenant_host)
    end
  end

  def uploaded_proxy_url
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = publish_assets(project, identifier: "proxied")
      record = Organizations::Model::Entry.for(model).new
      record.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      record.save!
      rails_storage_proxy_url(record.photo.blob, expires_in: Organizations::Model::Entry::FILE_URL_TTL, host: tenant_host)
    end
  end

  def publish_assets(project, identifier: "assets", owned: false)
    model = project.models.create!(name: identifier.humanize, identifier:, owned:)
    model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
    assert model.publish_later
    model.apply_publication!
    model.reload
  end

  def own_reader(model)
    user = Organizations::User.create!(
      first_name: "Own", last_name: "Reader", email: "member@example.com", password: "password",
      skip_default_group: true
    )
    role = Organizations::Role.create!(name: "Own #{SecureRandom.hex(2)}")
    role.permissions.create!(project: model.project.identifier, resource: model.identifier, action: "manage", scope: "own")
    group = Organizations::Group.create!(name: "Own #{SecureRandom.hex(2)}")
    group.group_roles.create!(role:)
    user.memberships.create!(group:)
    Organizations::User.create!(
      first_name: "No", last_name: "Access", email: "stranger@example.com", password: "password"
    )
    user
  end

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end
end
