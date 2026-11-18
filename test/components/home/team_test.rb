require "test_helper"

class Home::TeamTest < ViewComponent::TestCase
  test "the people and groups numbers open their lists and who never came in gets a row" do
    render_inline(Home::Team.new(count: 6, people_href: "/users", names: [ "Ana Silva", "Rui Costa" ], groups: 2, groups_href: "/groups",
                                 never: { count: 4, names: [ "Paulo Reis", "Lia Gomes", "Ivo Dias" ], href: "/users" }))

    assert_selector "a[href='/users']", text: I18n.t("home_blocks.team.people", count: 6)
    assert_selector "a[href='/groups']", text: I18n.t("home_blocks.team.groups", count: 2)
    assert_selector "li", text: I18n.t("home_blocks.team.never", count: 4)
    assert_selector "li", text: "Paulo Reis"
    assert_selector "li", text: I18n.t("home_blocks.team.more", count: 1).strip
  end

  test "without groups to read nor anyone missing it shows only the people" do
    render_inline(Home::Team.new(count: 1, people_href: "/users", names: [ "Ana Silva" ], never: { count: 0, names: [], href: "/users" }))

    assert_no_selector "a[href='/groups']"
    assert_no_selector "li"
  end
end
