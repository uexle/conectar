require "test_helper"

class Organizations::CatalogSlugTest < ActiveSupport::TestCase
  test "transliterates and slugs a display name" do
    assert_equal "anotacao", Organizations::CatalogSlug.from("Anotação")
    assert_equal "due_date", Organizations::CatalogSlug.from("Due Date")
    assert_equal "xx", Organizations::CatalogSlug.from("X")
    assert_equal "x123", Organizations::CatalogSlug.from("123")
    assert_equal "field", Organizations::CatalogSlug.from("???", fallback: "field")
  end

  test "avoids reserved names and taken siblings" do
    taken = %w[ title ]

    assert_equal "field_id", Organizations::CatalogSlug.unique("id", reserved: %w[ id ])
    assert_equal "title_2", Organizations::CatalogSlug.unique("title", taken: ->(candidate) { taken.include?(candidate) })
  end
end
