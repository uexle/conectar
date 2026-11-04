require "test_helper"

class DashboardHelperTest < ActionView::TestCase
  test "sidebar icons exist as phosphor duotone files" do
    dashboard_nav_catalog.each do |item|
      path = Rails.root.join("app/assets/svg/icons/phosphor/duotone/#{item[:icon]}.svg")
      assert path.file?, "#{item[:icon]} is missing at #{path}"
    end
  end

  test "the new shell's items use icons of the regular set" do
    dashboard_shell_layout.each { |item| assert_includes view.icon(item[:icon]), "<svg", item[:icon] }
  end

  test "breadcrumb house exists as phosphor fill" do
    path = Rails.root.join("app/assets/svg/icons/phosphor/fill/house.svg")
    assert path.file?, "fill house is missing at #{path}"
  end
end
