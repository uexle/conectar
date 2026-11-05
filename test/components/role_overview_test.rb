require "test_helper"

class RoleOverviewTest < ViewComponent::TestCase
  test "the title, who has the role, the actions and a card per project without permission" do
    role = Organizations::Role.new(name: "Viewer", identifier: "viewer")
    summary = Authorization::AccessSummary.for_permissions([ Struct.new(:project, :resource, :action, :scope).new("*", "users", "read", "all") ], environment: "Acme")
    render_inline RoleOverview.new(role:, audience: RoleAudiencePreview::AUDIENCE, summary:, outside: %w[ Clinic ], back_url: "/roles?record=1", editable: true) do |page|
      page.with_actions { "ACTIONS" }
    end

    assert_selector "h1", text: "Viewer"
    assert_selector "[data-role-holders]", text: /5 people have this role/
    assert_text "ACTIONS"
    assert_selector "[data-access-summary] section[data-reach='*']"
    assert_selector "section[data-outside][aria-label=Clinic]", text: "No permission in this project."
    assert_selector "a[hidden][href='/roles?record=1'][data-record-page-target=cancel]", visible: :all
    assert_text "What you see"
  end
end
