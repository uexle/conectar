require "test_helper"

class Formable::CatalogTest < ActiveSupport::TestCase
  setup do
    Platform::Organization.create!(name: "Acme", slug: "acme", created_by: platform_users(:one), plan: "test", status: "success")
    Platform::Organization.create!(name: "Beta", slug: "beta", created_by: platform_users(:two), plan: "test", status: "error")
  end

  test "a filter hash keeps the records with any of the values of each attribute" do
    assert_equal %w[ acme beta ], slugs(filter: { "status" => %w[ success error ] })
    assert_equal %w[ acme ], slugs(filter: { "status" => %w[ success canceled ] })
    assert_equal %w[ beta ], slugs(filter: { status: "error" })
  end

  test "unknown attributes and values in the filter hash are ignored" do
    assert_equal %w[ acme beta ], slugs(filter: { "name" => [ "Acme" ], "status" => [ "nope" ] })
    assert_equal({ "status" => [ "error" ] }, catalog.active_filters({ "status" => %w[ error nope ], "plan" => [ "test" ] }))
  end

  test "a single filter value still filters the first attribute" do
    assert_equal %w[ beta ], slugs(filter: "error")
    assert_equal %w[ acme beta ], slugs(filter: "nope")
  end

  private
  def catalog = Platform::Organization.listing_catalog

  def slugs(filter:)
    catalog.apply(Platform::Organization.where(slug: %w[ acme beta ]), filter:, sort: "name").map(&:slug)
  end
end
