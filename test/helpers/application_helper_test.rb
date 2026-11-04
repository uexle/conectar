require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "new interface is on unless LEGACY_INTERFACE is 1" do
    assert Rails.application.class.new_interface?({})
    assert Rails.application.class.new_interface?("NEW_INTERFACE" => "0", "LEGACY_INTERFACE" => "0")
    assert_not Rails.application.class.new_interface?("LEGACY_INTERFACE" => "1")
    assert new_interface?

    with_new_interface(false) { assert_not new_interface? }
  end
end
