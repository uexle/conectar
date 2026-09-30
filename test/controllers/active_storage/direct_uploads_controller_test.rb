require "test_helper"

class ActiveStorage::DirectUploadsControllerTest < ActionDispatch::IntegrationTest
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
  end

  teardown do
    sign_out
    destroy_tenant "acme"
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
  end

  private
  def tenant_host = "acme.conectar.localhost"

  def sign_in_tenant
    post tenant_login_url(host: tenant_host), params: {
      email: platform_users(:one).email,
      password: "password"
    }
  end

  def blob_params
    {
      blob: {
        filename: "note.txt",
        byte_size: 5,
        checksum: Digest::MD5.base64digest("hello"),
        content_type: "text/plain"
      }
    }
  end
end
