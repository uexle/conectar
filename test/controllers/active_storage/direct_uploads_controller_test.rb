require "test_helper"

class ActiveStorage::DirectUploadsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    sign_out
    destroy_tenant "acme", "other"
    Platform::Organization.delete_all
    ActiveStorage::Blob.destroy_all
  end

  test "rejects direct upload on the apex even with a platform session" do
    sign_in_as platform_users(:one)

    post rails_direct_uploads_url(host: "conectar.localhost"), params: blob_params, as: :json

    assert_response :unauthorized
  end

  test "rejects direct upload on a tenant host without a session" do
    post rails_direct_uploads_url(host: tenant_host), params: blob_params, as: :json

    assert_response :unauthorized
  end

  test "accepts direct upload on a tenant host with an organizations session" do
    sign_in_tenant

    assert_difference -> { ActiveStorage::Blob.count }, 1 do
      post rails_direct_uploads_url(host: tenant_host), params: blob_params, as: :json
    end

    assert_response :success
    assert response.parsed_body["signed_id"].present?
    assert ActiveStorage::Blob.last.key.start_with?("acme/")
  end

  test "rejects a direct upload with another tenant's session cookie" do
    use_other_tenant_session_cookie

    assert_no_difference -> { ActiveStorage::Blob.count } do
      post rails_direct_uploads_url(host: tenant_host), params: blob_params, as: :json
    end

    assert_response :unauthorized
  end

  test "rejects a direct upload authenticated with a tenant JWT" do
    token = issue_token(platform_users(:one).email)

    post rails_direct_uploads_url(host: tenant_host),
         params: blob_params,
         headers: bearer_header(token),
         as: :json

    assert_response :unauthorized
  end

  test "rejects a direct upload larger than the catalog ceiling" do
    sign_in_tenant

    oversized = blob_params
    oversized[:blob][:byte_size] = 6.megabytes
    post rails_direct_uploads_url(host: tenant_host), params: oversized, as: :json

    assert_response :unprocessable_entity
  end

  test "rate limits direct uploads per organizations user" do
    previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new(namespace: -> { Tenancy::CacheNamespace.call })
    sign_in_tenant

    30.times do |i|
      post rails_direct_uploads_url(host: tenant_host),
           params: blob_params(filename: "note-#{i}.txt"),
           as: :json
      assert_response :success
    end

    post rails_direct_uploads_url(host: tenant_host), params: blob_params, as: :json

    assert_response :too_many_requests
  ensure
    Rails.cache = previous_cache
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: {
      email: platform_users(:one).email,
      password: "password"
    }
  end

  def blob_params(filename: "note.txt")
    {
      blob: {
        filename:,
        byte_size: 5,
        checksum: Digest::MD5.base64digest("hello"),
        content_type: "text/plain"
      }
    }
  end
end
