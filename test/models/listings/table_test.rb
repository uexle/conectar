require "test_helper"

class Listings::TableTest < ActiveSupport::TestCase
  test "applies search filter and sort from the model catalog" do
    Platform::Organization.create!(
      name: "Acme",
      slug: "acme",
      created_by: platform_users(:one),
      plan: "free",
      status: "success"
    )
    Platform::Organization.create!(
      name: "Beta",
      slug: "beta",
      created_by: platform_users(:two),
      plan: "free",
      status: "error"
    )

    listing = Listings::Table.for(Platform::Organization, { filter: "error" })

    assert_equal [ "beta" ], listing.records.map(&:slug)
    assert listing.filter_active?
    assert listing.resettable?
    assert_equal "Error", listing.filter_caption
    assert_equal "arrows-down-up", listing.sort_icon

    sorted = Listings::Table.for(Platform::Organization, { sort: "name", dir: "desc" })

    assert_equal [ "beta", "acme" ], sorted.records.map(&:slug)
    assert sorted.sort_active?
    assert sorted.resettable?
    assert_equal "Name", sorted.sort_caption
    assert_equal "arrow-down", sorted.sort_icon

    defaulted = Listings::Table.for(Platform::Organization, { q: "acme" })

    assert_not defaulted.filter_active?
    assert_not defaulted.sort_active?
    assert_not defaulted.resettable?

    acme = sorted.records.find { |organization| organization.slug == "acme" }
    assert_equal "Acme", sorted.cell(acme, "name")
    assert_equal "Ready", sorted.cell(acme, "status")
    assert_equal "Free", sorted.cell(acme, "plan")
    assert_equal "One User", sorted.cell(acme, "created_by")
  end
end
