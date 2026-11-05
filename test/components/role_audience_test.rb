require "test_helper"

class RoleAudienceTest < ViewComponent::TestCase
  AUDIENCE = RoleAudiencePreview::AUDIENCE

  test "one row per group with its people, and the groups the actor does not read" do
    render_preview(:default, from: RoleAudiencePreview)
    assert_text "5 people in 3 groups"
    assert_selector "[data-role-groups] li", count: 3
    assert_selector "li", text: /Receptionist team\s*5 people/
    assert_selector "li [role=group][aria-label='Ana Lima, Carla Dias, Diego Alves, Mariana Souza, and Rafael Costa']"
    assert_selector "li", text: /Night shift\s*Nobody in this group yet/
    assert_selector "li", text: "1 other group"
  end

  test "says when no group has the role" do
    render_preview(:nobody, from: RoleAudiencePreview)
    assert_text "No group has this role yet."
    assert_no_selector "[data-role-groups]"
  end

  test "the line under the name: people, three groups and how many more" do
    render_preview(:holders, from: RoleAudiencePreview)
    assert_selector "[data-role-holders]", text: /5 people have this role/
    assert_selector "[data-role-holders] > *", text: "Receptionist team", count: 2
    assert_selector "[data-role-holders] > *", text: "+2 groups", count: 1
    @page = nil

    render_inline RoleHolders.new(audience: { groups: [], hidden: 0, people: [] })
    assert_selector "[data-role-holders]", text: "No groups yet"
    assert_no_text "has this role"
  end
end
