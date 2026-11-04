require "test_helper"

class Formable::TableTest < ActiveSupport::TestCase
  # A test-only catalog: migrated audit/mail models no longer present themselves as tables.
  class CatalogOrganization < Platform::Organization
    def self.model_name = Platform::Organization.model_name

    listed_by columns: %w[ id name status ],
      types: { status: { kind: :enumeration, values: Platform::Organization::STATUSES, colors: { success: "success" } } },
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

    listing = Formable::Table.for(Platform::Organization, { filter: "error" })

    assert_equal [ "beta" ], listing.records.map(&:slug)
    assert listing.filter_active?
    assert listing.resettable?
    assert_equal "Error", listing.filter_caption
    assert_equal "arrows-down-up", listing.sort_icon

    sorted = Formable::Table.for(Platform::Organization, { sort: "name", dir: "desc" })

    assert_equal [ "beta", "acme" ], sorted.records.map(&:slug)
    assert sorted.sort_active?
    assert sorted.resettable?
    assert_equal "Name", sorted.sort_caption
    assert_equal "arrow-down", sorted.sort_icon

    defaulted = Formable::Table.for(Platform::Organization, { q: "acme" })

    assert_not defaulted.filter_active?
    assert_not defaulted.sort_active?
    assert defaulted.resettable?

    acme = sorted.records.find { |organization| organization.slug == "acme" }
    assert_equal "Acme", sorted.cell(acme, "name")
    assert_equal "Ready", sorted.cell(acme, "status")
    assert_equal "Test", sorted.cell(acme, "plan")
    assert_equal "One User", sorted.cell(acme, "created_by")
  end

  test "enumeration presentation comes from the catalog of a model still using tables" do
    listing = Formable::Table.for(CatalogOrganization, {})
    rule = listing.catalog.rule_for("status")
    assert_equal "enumeration", rule[:kind]
    assert_equal "success", rule[:enum_colors]["success"]
    assert_equal "Ready", listing.cell(Platform::Organization.new(status: "success"), "status")
  end

  test "row actions stay hidden until a record on the page has an action url" do
    empty = Formable::Table.for(Platform::Organization, {}, destroy_path: ->(_organization) { "/organizations/1" })

    assert empty.row_actions?
    assert_not empty.row_actions_visible?

    organization = Platform::Organization.create!(
      name: "Acme",
      slug: "acmeact",
      created_by: platform_users(:one),
      plan: "test",
      status: "success"
    )
    visible = Formable::Table.for(
      Platform::Organization,
      {},
      destroy_path: ->(record) { "/organizations/#{record.id}" if record.slug == "acmeact" }
    )
    hidden = Formable::Table.for(Platform::Organization, {}, destroy_path: ->(_record) { nil })

    assert visible.row_actions_visible?
    assert_equal "/organizations/#{organization.id}", visible.row_action_urls(organization)[:destroy]
    assert_not hidden.row_actions_visible?
  end

  test "page new is a listing path distinct from the create modal" do
    listing = Formable::Table.for(Platform::Organization, {}, new_path: "/organizations/new")

    assert listing.page_new?
    assert listing.new?
    assert_not listing.create?
    assert_equal "/organizations/new", listing.new_path
  end

  test "applies the catalog default direction unless the params set one" do
    older = Platform::Organization.create!(name: "Acme", slug: "acme", created_by: platform_users(:one), status: "success")
    newer = Platform::Organization.create!(name: "Beta", slug: "beta", created_by: platform_users(:two), status: "success")
    Platform::Organization.where(id: older.id).update_all(created_at: 1.day.ago)

    assert_equal [ newer.id, older.id ], Formable::Table.for(CatalogOrganization, {}).records.map(&:id)
    assert_equal [ older.id, newer.id ], Formable::Table.for(CatalogOrganization, { dir: "asc" }).records.map(&:id)
    assert_equal [ newer.id, older.id ], Formable::Table.for(CatalogOrganization, { dir: "bogus" }).records.map(&:id)
  end

  test "breaks sort ties by id in the sort direction" do
    tied = Platform::Group.order(:id).limit(3).to_a
    Platform::Group.where(id: tied.map(&:id)).update_all(name: "Tied")

    ascending = Formable::Table.for(Platform::Group, { sort: "name", dir: "asc", q: "Tied" }).records.map(&:id)
    descending = Formable::Table.for(Platform::Group, { sort: "name", dir: "desc", q: "Tied" }).records.map(&:id)

    assert_equal tied.map(&:id).sort, ascending
    assert_equal tied.map(&:id).sort.reverse, descending
  end

  test "searches for like wildcards as plain text" do
    Platform::Group.order(:id).limit(2).zip([ "100% sure", "1000 sure" ]) { |group, name| group.update_columns(name:) }

    assert_equal [ "100% sure" ], Formable::Table.for(Platform::Group, { q: "100%" }).records.map(&:name)
    assert_equal [], Formable::Table.for(Platform::Group, { q: "1_0" }).records.map(&:name)
  end
end
