require "test_helper"

class LogContext::RequestTagsTest < ActiveSupport::TestCase
  test "names the surface and the tenant from the host" do
    {
      "conectar.localhost" => [ "surface=portal" ],
      "admin.conectar.localhost" => [ "surface=admin" ],
      "acme.conectar.localhost" => [ "surface=tenant", "tenant=acme" ]
    }.each do |host, tags|
      assert_equal tags, LogContext::RequestTags.for(request(host)), host
    end
  end

  test "the tenant API is its own surface and keeps the tenant" do
    assert_equal [ "surface=api", "tenant=acme" ], LogContext::RequestTags.for(request("acme.conectar.localhost", "/api/projects"))
  end

  test "request tags are configured for every environment" do
    assert_equal 2, Rails.application.config.log_tags.size
  end

  private
  def request(host, path = "/")
    ActionDispatch::TestRequest.create("HTTP_HOST" => host, "PATH_INFO" => path)
  end
end
