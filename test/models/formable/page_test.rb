require "test_helper"

class Formable::PageTest < ActiveSupport::TestCase
  test "pages a relation without dropping later records" do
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
    scope = Platform::Organization.listing

    first = Formable::Page.new(scope, page: 1, per: 1)
    second = Formable::Page.new(scope, page: 2, per: 1)

    assert_equal 2, first.total
    assert_equal 2, first.pages
    assert_equal [ "acme" ], first.records.map(&:slug)
    assert_equal [ "beta" ], second.records.map(&:slug)
    assert_equal 1, first.from
    assert_equal 1, first.to
    assert_equal 2, second.from
  end

  test "clamps an out of range page" do
    page = Formable::Page.new(Platform::Organization.listing, page: 9, per: 20)

    assert_equal 1, page.page
    assert page.empty?
  end
end
