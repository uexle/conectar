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

    published = Rails.root.join("app/assets/svg/icons/phosphor/duotone/rows.svg")
    assert published.file?, "rows is missing at #{published}"
  end

  test "the new shell's items use icons of the regular set" do
    view.tenant_shell_layout.flat_map { |entry| entry && (entry[:items] || [ entry ]) }.compact.each do |item|
      assert_includes view.icon(item[:icon]), "<svg", item[:key]
    end
  end
end
