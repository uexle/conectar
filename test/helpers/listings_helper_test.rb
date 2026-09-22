require "test_helper"

class ListingsHelperTest < ActionView::TestCase
  test "listing icons exist as phosphor regular files" do
    %w[ magnifying-glass funnel arrows-down-up arrow-up arrow-down arrow-counter-clockwise plus eye pencil-simple trash x ].each do |name|
      path = Rails.root.join("app/assets/svg/icons/phosphor/regular/#{name}.svg")
      assert path.file?, "#{name} is missing at #{path}"
    end
  end
end
