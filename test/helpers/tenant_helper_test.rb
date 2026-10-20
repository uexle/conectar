require "test_helper"

class TenantHelperTest < ActionView::TestCase
  test "sidebar icons exist as phosphor duotone files" do
    tenant_nav_catalog.each do |item|
      path = Rails.root.join("app/assets/svg/icons/phosphor/duotone/#{item[:icon]}.svg")
      assert path.file?, "#{item[:icon]} is missing at #{path}"
    end

    sections = tenant_nav_sections.keys
    tenant_nav_catalog.filter_map { |item| item[:section] }.each do |section|
      assert_includes sections, section
    end

    published = Rails.root.join("app/assets/svg/icons/phosphor/duotone/stack-simple.svg")
    assert published.file?, "stack-simple is missing at #{published}"
  end
end
