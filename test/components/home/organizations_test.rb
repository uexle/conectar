require "test_helper"

class Home::OrganizationsTest < ViewComponent::TestCase
  test "queue shows the existing phase percent and only running states have progress bars" do
    organizations = %w[ processing error canceling requested ].map do |status|
      Platform::Organization.new(id: 1, name: "Acme", slug: "acme", status:, provisioning_phase: "database")
    end
    render_inline Home::Organizations.new(organizations:, provisioning: true)
    assert_selector "li", count: 4
    assert_selector "progress", count: 2
    assert_selector "progress[value='40']"
    assert_selector "li", text: "40%", count: 2
    assert_selector "a[href='/organizations?record=1']", count: 4
    assert_no_selector "form, button"
  end

  test "recent rows show owner plan state and creation date" do
    organization = Platform::Organization.new(id: 1, name: "Acme", slug: "acme", status: "success", plan: "test", created_at: Time.current, created_by: platform_users(:one))
    render_inline Home::Organizations.new(organizations: [ organization ])
    assert_selector "li", text: organization.created_by.name
    assert_selector "li", text: organization.created_by.email
    assert_selector "li", text: I18n.t("organization_screens.plans.test")
    assert_selector "li", text: I18n.l(Date.current)
    assert_no_selector "progress"
  end
end
