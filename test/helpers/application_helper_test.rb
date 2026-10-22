require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "new interface is off unless NEW_INTERFACE is 1" do
    assert_not Rails.configuration.x.new_interface

    with_new_interface(true) { assert new_interface? }
  end
end
