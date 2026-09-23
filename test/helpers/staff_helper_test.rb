require "test_helper"

class StaffHelperTest < ActionView::TestCase
  test "sidebar icons exist as phosphor duotone files" do
    staff_nav_catalog.each do |item|
      path = Rails.root.join("app/assets/svg/icons/phosphor/duotone/#{item[:icon]}.svg")
      assert path.file?, "#{item[:icon]} is missing at #{path}"
    end
  end
end
