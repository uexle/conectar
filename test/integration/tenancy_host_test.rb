require "test_helper"

class TenancyHostTest < ActionDispatch::IntegrationTest
  test "serves the home on the apex" do
    get root_url

    assert_response :success
  end

  test "does not serve the home on a tenant host" do
    get "http://acme.conectar.localhost/"

    assert_response :not_found
  end

  test "does not serve the portal home on admin" do
    get "http://admin.conectar.localhost/"

    assert_redirected_to staff_login_url(host: "admin.conectar.localhost")
  end

  test "redirects www to the apex" do
    get "http://www.conectar.localhost/"

    assert_response :moved_permanently
    assert_equal "http://conectar.localhost/", response.location
  end

  test "health check stays unconstrained" do
    host! "localhost"
    get rails_health_check_path

    assert_response :success
  end
end
