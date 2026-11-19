require "test_helper"

class CommandPaletteTest < ViewComponent::TestCase
  ENTRIES = [
    { item: { key: "home", label: "Home", path: "/acme", icon: "house", current: false } },
    { item: { key: "projects", label: "Projects", path: "/projects", icon: "folders", current: false } },
    { section: "Models", items: [
      { key: "models", label: "Models", path: "/acme/models", icon: "stack", current: false },
      { key: "model_1", label: "Orders", path: "/acme/orders", icon: "stack-simple", current: true }
    ] },
    { section: "Access", items: [ { key: "users", label: "Users", path: "/users", icon: "user-list", current: false } ] }
  ].freeze
  PROJECTS = [ { name: "Loja Aurora", path: "/aurora", current: true }, { name: "Clínica Vida", path: "/vida", current: false } ].freeze
  ACCOUNT = { name: "Ana Lima", caption: "Owner", path: "/account", logout_path: "/logout" }.freeze

  def palette(**overrides)
    render_inline(CommandPalette.new(entries: ENTRIES, projects: PROJECTS, account: ACCOUNT, records_path: "/palette/records?project=abc", **overrides))
  end

  test "is a named dialog around a search box that drives a listbox" do
    palette

    assert_selector "dialog[aria-label='Command palette']", visible: :all
    assert_selector "dialog input[role=combobox][aria-autocomplete=list][aria-expanded=true]", visible: :all
    listbox = page.find("dialog [role=listbox]", visible: :all)
    assert_equal listbox[:id], page.find("dialog input[role=combobox]", visible: :all)["aria-controls"]
    assert_selector "dialog [role=status][aria-live=polite]", visible: :all
  end

  test "go to lists the items of the sidebar with their section, the account and the other projects" do
    palette

    links = page.all("dialog [role=option]", visible: :all)
    assert_equal [ "/acme", "/projects", "/acme/models", "/acme/orders", "/users", "/account", "/vida" ], links.map { |link| link["href"] }
    assert_equal [ "Home", "Projects", "Models Models", "Orders Models", "Users Access", "Account", "Switch to Clínica Vida Project" ], links.map { |link| link["data-search"] }
    assert_selector "dialog [role=group] p", text: "Go to", visible: :all
    assert_no_selector "dialog [role=option]", text: "Switch to Loja Aurora", visible: :all
  end

  test "the account is not listed twice when the sidebar already has it" do
    palette(entries: ENTRIES + [ { item: { key: "account", label: "Account", path: "/account", icon: "user", current: false } } ])

    assert_selector "dialog [role=option][href='/account']", count: 1, visible: :all
  end

  test "the screens an area stands for come after the sidebar's items, with the area as hint" do
    palette(screens: [ { label: "Groups", path: "/groups", icon: "users-three", hint: "People and access" },
                       { label: "Emails", path: "/emails", icon: "envelope-simple", hint: "Activity" } ])

    links = page.all("dialog [role=option]", visible: :all)
    assert_equal [ "/acme", "/projects", "/acme/models", "/acme/orders", "/users", "/groups", "/emails", "/account", "/vida" ], links.map { |link| link["href"] }
    assert_selector "dialog [role=option][href='/groups'][data-search='Groups People and access'] span", text: "People and access", visible: :all
  end

  test "without records nor projects (admin and portal) there is no Records group and no switch" do
    palette(projects: [], records_path: nil)

    assert_equal [ "/acme", "/projects", "/acme/models", "/acme/orders", "/users", "/account" ], page.all("dialog [role=option]", visible: :all).map { |link| link["href"] }
    assert_no_selector "dialog [data-command-palette-target~=recordsGroup]", visible: :all
    assert_no_selector "dialog [role=option]", text: "Switch to", visible: :all
    assert_selector "dialog input[placeholder='Search pages and actions…'][aria-label='Search pages and actions…']", visible: :all
  end

  test "a destination of Go to with a key shows it after G; the others show none" do
    palette(screens: [ { label: "Groups", path: "/groups", icon: "users-three", hint: "People and access" } ])

    keys = page.all("dialog a[role=option]", visible: :all).to_h { |link| [ link["href"], link["data-go-key"] ] }
    assert_equal({ "/acme" => "H", "/projects" => "P", "/acme/models" => "S", "/acme/orders" => nil, "/users" => nil,
                   "/groups" => nil, "/account" => "M", "/vida" => nil }, keys)
    assert_selector "dialog a[role=option][href='/acme'] kbd", text: "G H", exact_text: true, visible: :all
    assert_selector "dialog a[role=option][href='/account'] kbd", text: "G M", exact_text: true, visible: :all
    assert_no_selector "dialog a[role=option][href='/acme/orders'] kbd, dialog a[role=option][href='/vida'] kbd, dialog a[role=option][href='/groups'] kbd", visible: :all
  end

  test "each host's destinations have their own letter" do
    portal = [ { item: { key: "home", label: "Home", path: "/dashboard", icon: "house" } }, { item: { key: "organization", label: "Environment", path: "/dashboard/organization", icon: "stack" } },
               { item: { key: "plan", label: "Plan", path: "/dashboard/plan", icon: "invoice" } } ]
    palette(entries: portal, projects: [], records_path: nil)
    assert_equal %w[ H E P M ], page.all("dialog a[role=option]", visible: :all).map { |link| link["data-go-key"] }

    admin = [ { item: { key: "home", label: "Home", path: "/", icon: "house" } }, { section: "Platform", items: [ { key: "organizations", label: "Organizations", path: "/organizations", icon: "stack" } ] },
              { section: "Team", items: [ { key: "access", label: "People and access", path: "/users", icon: "users" }, { key: "activity", label: "Activity", path: "/audit", icon: "pulse" } ] } ]
    palette(entries: admin, projects: [], records_path: nil)
    assert_equal %w[ H O U A M ], page.all("dialog a[role=option]", visible: :all).map { |link| link["data-go-key"] }
  end

  test "only the actions carry their icon in an outlined square" do
    palette

    assert_selector "dialog [role=option] > svg", count: 7, visible: :all
    assert_no_selector "dialog [role=option] > span.border", visible: :all
    action = Nokogiri::HTML.fragment(rendered_content[%r{<template.*?</template>}m])
    assert action.at_css("[role=option] > span[data-icon].border > svg")
    assert action.at_css("kbd[hidden][data-shortcut]")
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
