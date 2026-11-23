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

  test "query_errors reads strictly what apply ignores, by parameter" do
    statuses = Platform::Organization::STATUSES
    sorts = %w[ id name slug status plan ]

    assert_empty catalog.query_errors
    assert_empty catalog.query_errors(q: " ", filter: "", sort: "", dir: "")
    assert_empty catalog.query_errors(q: "acme", filter: { "status" => [ "success", "error" ] }, sort: "name", dir: "desc")
    assert_empty catalog.query_errors(filter: { status: "success" })
    assert_equal({ "q" => [ :single ], "sort" => [ :single ], "dir" => [ :single ] }, catalog.query_errors(q: [ "a" ], sort: [ "id" ], dir: { "a" => "asc" }))
    assert_equal({ "sort" => [ :inclusion, sorts ], "dir" => [ :inclusion, %w[ asc desc ] ] }, catalog.query_errors(sort: "created_at", dir: "up"))
    assert_equal({ "filter" => [ :filter_format ] }, catalog.query_errors(filter: "success"))
    assert_equal({ "filter" => [ :filter_format ] }, catalog.query_errors(filter: [ "success" ]))
    assert_equal({ "filter[name]" => [ :not_filterable ], "filter[status]" => [ :inclusion, statuses ] },
                 catalog.query_errors(filter: { "name" => [ "Acme" ], "status" => %w[ success nope ] }))
    assert_equal({ "filter[status]" => [ :filter_format ] }, catalog.query_errors(filter: { "status" => { "a" => "success" } }))
  end

  test "apply stays tolerant of what query_errors refuses" do
    assert_equal %w[ acme beta ], catalog.apply(Platform::Organization.where(slug: %w[ acme beta ]), filter: "nope", sort: "nope", dir: "up").map(&:slug)
  end

  private
  def catalog = Platform::Organization.listing_catalog

  def slugs(filter:)
    catalog.apply(Platform::Organization.where(slug: %w[ acme beta ]), filter:, sort: "name").map(&:slug)
  end
end
