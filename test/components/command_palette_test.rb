require "test_helper"

class CommandPaletteTest < ViewComponent::TestCase
  ENTRIES = AppShellTest::ENTRIES
  PROJECTS = AppShellTest::PROJECTS

  def palette(**overrides)
    render_inline(CommandPalette.new(entries: ENTRIES, projects: PROJECTS, records_path: "/palette/records?project=abc", **overrides))
  end

  test "is a named dialog around a search box that drives a listbox" do
    palette

    assert_selector "dialog[aria-label='Command palette']", visible: :all
    assert_selector "dialog input[role=combobox][aria-autocomplete=list][aria-expanded=true]", visible: :all
    listbox = page.find("dialog [role=listbox]", visible: :all)
    assert_equal listbox[:id], page.find("dialog input[role=combobox]", visible: :all)["aria-controls"]
    assert_selector "dialog [role=status][aria-live=polite]", visible: :all
  end

  test "go to lists the items of the sidebar with their section and the other projects" do
    palette

    links = page.all("dialog [role=option]", visible: :all)
    assert_equal [ "/acme", "/projects", "/acme/models", "/acme/orders", "/users", "/vida" ], links.map { |link| link["href"] }
    assert_equal [ "Home", "Projects", "Models Models", "Orders Models", "Users Access", "Switch to Clínica Vida Project" ], links.map { |link| link["data-search"] }
    assert_selector "dialog [role=group] p", text: "Go to", visible: :all
    assert_no_selector "dialog [role=option]", text: "Switch to Loja Aurora", visible: :all
  end

  test "asks for records only when the shell gave it a path" do
    palette

    assert_selector "dialog[data-records-url='/palette/records?project=abc']", visible: :all
    assert_selector "dialog [data-command-palette-target~=recordsGroup]", visible: :all

    palette(records_path: nil)

    assert_no_selector "dialog[data-records-url]", visible: :all
    assert_no_selector "dialog [data-command-palette-target~=recordsGroup]", visible: :all
  end

  test "shows the keys it answers to in the footer" do
    palette

    assert_selector "dialog kbd", text: "↑ ↓", visible: :all
    assert_selector "dialog kbd", text: "↵", visible: :all
    assert_selector "dialog kbd", text: "esc", minimum: 1, visible: :all
  end

  test "actions are read by the controller from a template" do
    palette

    assert_selector "dialog template[data-command-palette-target=actionTemplate]", visible: :all
    assert_selector "dialog [data-command-palette-target=actionsBody]", visible: :all
  end
end
