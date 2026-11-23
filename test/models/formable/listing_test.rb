require "test_helper"

class Formable::ListingTest < ActiveSupport::TestCase
  # A test-only catalog with a typed enumeration and a descending default.
  class CatalogOrganization < Platform::Organization
    def self.model_name = Platform::Organization.model_name

    queried_by types: { status: { kind: :enumeration, values: Platform::Organization::STATUSES, colors: { success: "success" } } },
      sorts: %w[ created_at ], default_sort: "created_at", default_dir: "desc"
  end
  test "applies search filter and sort from the model catalog" do
    Platform::Organization.create!(
      name: "Acme",
      slug: "acme",
      created_by: platform_users(:one),
      plan: "test",
      status: "success"
    )
    Platform::Organization.create!(
      name: "Beta",
      slug: "beta",
      created_by: platform_users(:two),
      plan: "test",
      status: "error"
    )

    listing = Formable::Listing.for(Platform::Organization, { filter: "error" })

    assert_equal [ "beta" ], listing.records.map(&:slug)
    assert listing.filter_active?
    assert listing.resettable?
    assert_equal "Error", listing.label("status", "error")

    sorted = Formable::Listing.for(Platform::Organization, { sort: "name", dir: "desc" })

    assert_equal [ "beta", "acme" ], sorted.records.map(&:slug)
    assert sorted.sort_active?
    assert sorted.resettable?

    defaulted = Formable::Listing.for(Platform::Organization, { q: "acme" })

    assert_not defaulted.filter_active?
    assert_not defaulted.sort_active?
    assert defaulted.resettable?
  end

  test "the catalog keeps the enumeration rule of a typed column" do
    rule = Formable::Listing.for(CatalogOrganization, {}).catalog.rule_for("status")

    assert_equal "enumeration", rule[:kind]
    assert_equal "success", rule[:enum_colors]["success"]
  end

  test "applies the catalog default direction unless the params set one" do
    older = Platform::Organization.create!(name: "Acme", slug: "acme", created_by: platform_users(:one), status: "success")
    newer = Platform::Organization.create!(name: "Beta", slug: "beta", created_by: platform_users(:two), status: "success")
    Platform::Organization.where(id: older.id).update_all(created_at: 1.day.ago)

    assert_equal [ newer.id, older.id ], Formable::Listing.for(CatalogOrganization, {}).records.map(&:id)
    assert_equal [ older.id, newer.id ], Formable::Listing.for(CatalogOrganization, { dir: "asc" }).records.map(&:id)
    assert_equal [ newer.id, older.id ], Formable::Listing.for(CatalogOrganization, { dir: "bogus" }).records.map(&:id)
  end

  test "query is what the listing applies, as the API reads it" do
    listing = ->(params) { Formable::Listing.for(Platform::Organization, params).query }

    assert_equal({}, listing.({}))
    assert_equal({}, listing.({ page: "3", sort: "id", dir: "asc", record: "1", density: "compact" }))
    assert_equal({ "q" => "ac", "filter" => { "status" => %w[ error success ] }, "sort" => "name", "dir" => "desc" },
      listing.({ q: "ac", filter: { status: %w[ error success bogus ], plan: %w[ test ] }, sort: "name", dir: "desc", page: "2" }))
    assert_equal({ "filter" => { "status" => %w[ error ] } }, listing.({ filter: "error" }))
    assert_equal({}, listing.({ filter: "bogus", sort: "bogus", dir: "sideways" }))
    assert_equal({ "sort" => "id", "dir" => "desc" }, listing.({ dir: "desc" }))
  end

  test "breaks sort ties by id in the sort direction" do
    tied = Platform::Group.order(:id).limit(3).to_a
    Platform::Group.where(id: tied.map(&:id)).update_all(name: "Tied")

    ascending = Formable::Listing.for(Platform::Group, { sort: "name", dir: "asc", q: "Tied" }).records.map(&:id)
    descending = Formable::Listing.for(Platform::Group, { sort: "name", dir: "desc", q: "Tied" }).records.map(&:id)

    assert_equal tied.map(&:id).sort, ascending
    assert_equal tied.map(&:id).sort.reverse, descending
  end

  test "searches for like wildcards as plain text" do
    Platform::Group.order(:id).limit(2).zip([ "100% sure", "1000 sure" ]) { |group, name| group.update_columns(name:) }

    assert_equal [ "100% sure" ], Formable::Listing.for(Platform::Group, { q: "100%" }).records.map(&:name)
    assert_equal [], Formable::Listing.for(Platform::Group, { q: "1_0" }).records.map(&:name)
  end
end
