require "test_helper"

class RequestContextTest < ActiveSupport::TestCase
  test "web controllers are the web origin and the API says so" do
    assert_equal "web", ApplicationController.new.send(:request_source)
    assert_equal "api", Api::BaseController.new.send(:request_source)
  end

  test "both controller families run it" do
    [ ApplicationController, Api::BaseController ].each do |controller|
      assert_includes controller._process_action_callbacks.map(&:filter), :set_request_context, controller.name
    end
  end
end
