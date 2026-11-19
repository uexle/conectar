require "test_helper"

class AppShellTest < ViewComponent::TestCase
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

  def shell(**overrides)
    args = { entries: ENTRIES, home_path: "/acme", trail: [ { label: "Models", path: "/acme/models" }, { label: "Orders" } ],
             account: { name: "Ana Lima", caption: "Owner", path: "/account", logout_path: "/logout" },
             project: { name: "Loja Aurora" }, projects: PROJECTS }.merge(overrides)
    render_inline(AppShell.new(**args)) { |component| yield component if block_given?; "Page" }
  end

  test "docks a sidebar with the items under static section kickers" do
    shell

    assert_selector "aside#app-shell-sidebar[data-collapsed=false] nav[aria-label=Navigation]"
    assert_selector "aside nav > ul > li a[data-nav-key=home]", text: "Home"
    assert_selector "aside nav p", text: "Models"
    assert_selector "aside nav p", text: "Access"
    assert_equal %w[ home projects models model_1 users ], page.all("aside nav a[data-nav-key]", visible: :all).map { |link| link["data-nav-key"] }
    assert_no_selector "aside nav button"
    assert_selector "aside nav ul[aria-labelledby]", count: 2
  end

  test "offers the palette from a button with the shortcut and from the rail as a tooltip" do
    shell

    assert_selector "aside button[aria-label='Search or go to…'][aria-keyshortcuts='Meta+K Control+K /'][data-action='command-palette#open']"
    assert_selector "aside button kbd", text: "⌘ K", exact_text: true, visible: :all
    assert_selector "aside [role=tooltip]", text: "Search or go to… (⌘ K)", visible: :all
    assert_selector "[data-controller~='command-palette'] dialog[aria-label='Command palette']", visible: :all, count: 1
  end

  test "flags only the item of the page as current" do
    shell

    assert_selector "aside nav a[aria-current=page]", count: 1
    assert_selector "aside nav a[aria-current=page][data-nav-key=model_1]", text: "Orders"
  end

  test "an item keeps its label as accessible name and as a tooltip for the rail" do
    shell

    assert_selector "aside nav a[data-nav-key=users][aria-label=Users]"
    assert_selector "aside nav [role=tooltip]", text: "Users", visible: :all
  end

  test "collapsed starts in the rail with the toggle offering to expand" do
    shell(collapsed: true)

    assert_selector "aside[data-collapsed=true]"
    assert_selector "aside button[aria-expanded=false][aria-label='Expand sidebar'][data-action='app-shell#toggle']"
    assert_selector "aside button[data-app-shell-collapse-label='Collapse sidebar'][data-app-shell-expand-label='Expand sidebar']"
  end

  test "open sidebar offers to collapse it" do
    shell

    assert_selector "aside button[aria-expanded=true][aria-label='Collapse sidebar']"
  end

  test "the project switcher lists the projects and marks the current one" do
    shell

    assert_selector "aside [data-controller='ui--popover ui--menu'] button[aria-haspopup=menu][popovertarget]", text: "Loja Aurora"
    assert_selector "aside [role=menu] a[role=menuitem][href='/aurora'][aria-current=true]", text: "Loja Aurora", visible: :all
    assert_selector "aside [role=menu] a[role=menuitem][href='/vida']", text: "Clínica Vida", visible: :all
    assert_no_selector "aside [role=menu] a[href='/vida'][aria-current]", visible: :all
  end

  test "its trigger points at the panel and the avatar does not repeat the name" do
    shell

    trigger = page.find("aside button[aria-haspopup=menu]", text: "Loja Aurora")
    assert_selector "##{trigger["popovertarget"]}[role=menu]", visible: :all
    assert_selector "aside button[aria-haspopup=menu] span[aria-hidden=true] [role=img][aria-label='Loja Aurora']", visible: :all
  end

  test "the switcher and the account buttons keep a name when the rail hides their text" do
    [ false, true ].each do |collapsed|
      shell(collapsed:)

      assert_selector "aside button[aria-haspopup=menu][aria-label='Loja Aurora']", visible: :all
      assert_selector "aside button[aria-haspopup=menu][aria-label='Ana Lima, Owner']", visible: :all
    end
  end

  test "without a project there is no switcher" do
    shell(project: nil, projects: [])

    assert_no_selector "aside [aria-label=Project]", visible: :all
  end

  test "the account menu links to the account and logs out with a DELETE form" do
    shell

    assert_selector "aside button[aria-haspopup=menu]", text: "Ana Lima"
    assert_selector "aside button", text: "Owner"
    assert_selector "aside [role=menu] a[role=menuitem][href='/account']", text: "Account", visible: :all
    assert_selector "aside [role=menu] form[action='/logout'] input[name=_method][value=delete]", visible: :all
    assert_selector "aside [role=menu] form[action='/logout'] button[role=menuitem]", text: "Log out", visible: :all
  end

  test "the top bar has the trail ending in the current page and, in this order, what the page hands over" do
    shell do |component|
      component.with_theme { "Theme" }
      component.with_api { "API" }
      component.with_modes { "Data · Structure" }
      component.with_presence { "Presence" }
    end

    assert_selector "header nav[aria-label=Breadcrumb] a[href='/acme/models']", text: "Models"
    assert_selector "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Orders"
    assert_equal "PresenceData · StructureAPITheme", page.find("header > div.shrink-0").text
  end

  test "the top bar draws only what it got, and nothing on the right without it" do
    shell { |component| component.with_modes { "Data · Structure" } }
    assert_equal "Data · Structure", page.find("header > div.shrink-0").text

    shell
    assert_no_selector "header > div.shrink-0"
  end

  test "the shell has no generic slot for the page's actions" do
    assert_not AppShell.new(entries: [], home_path: "/", trail: [], account: {}).respond_to?(:with_actions)
    assert_not AppShell::Topbar.new(trail: []).respond_to?(:with_actions)
  end

  test "without a project the sidebar goes from the lockup straight to the search, with no host label" do
    shell(project: nil, projects: [])
    assert_no_selector "aside [aria-label=Project]", visible: :all
    assert_no_selector "aside [data-host]"
    assert_no_text "Administration"
    assert_selector "aside#app-shell-sidebar > div:has(> a) + div button[aria-haspopup=dialog]", text: "Search"
  end

  test "the palette gets the screens an area stands for, with the area as hint" do
    shell(screens: [ { label: "Groups", path: "/groups", icon: "users-three", hint: "People and access" } ])

    assert_selector "dialog a[role=option][href='/groups']", text: /Groups\s*People and access/, visible: :all
  end

  test "the shell runs the keyboard: G goes to what the palette offers, / opens it" do
    shell

    assert_selector "[data-controller~=keyboard][data-action~='keydown@window->keyboard#press'][data-action~='keyboard:palette->command-palette#open']"
    assert_equal %w[ H P S M ], page.all("dialog a[data-go-key]", visible: :all).map { |link| link["data-go-key"] }
    assert_no_selector "aside nav a[data-go-key], dialog a[data-go-key][href='/acme/orders'], dialog a[data-go-key][href='/users']", visible: :all
  end

  test "G's feedback: each sidebar item and the profile hide their letter until armed, a chip lists the sequence, a status says it" do
    shell

    assert_selector ".group\\/shell[data-keyboard-going-value='Going to %{name}']"
    hints = page.all("aside#app-shell-sidebar [data-go-hint]", visible: :all)
    assert_equal %w[ H P S M ], hints.map { |hint| hint["data-go-hint"] }
    assert hints.all? { |hint| hint[:class].include?(AppShell::GO_HINT) && hint["aria-hidden"] == "true" }
    assert_selector "aside#app-shell-sidebar a[aria-label=Projects] [data-go-hint=P] kbd", text: "P", visible: :all
    assert_selector "aside#app-shell-sidebar button[aria-haspopup=menu] [data-go-hint=M]", visible: :all
    assert_no_selector "aside#app-shell-sidebar a[aria-label=Orders] [data-go-hint], aside#app-shell-sidebar a[aria-label=Users] [data-go-hint]", visible: :all

    assert_equal [ "G", "H", "P", "S", "M" ], page.all("[data-keyboard-target=chip][aria-hidden=true] kbd", visible: :all).map { |kbd| kbd.text(:all) }
    assert_selector "[data-keyboard-target=chip] [data-go-hint=S]", text: "Models", visible: :all
    assert_selector "div[aria-hidden=true].bg-ui-veil.pointer-events-none", visible: :all
    assert_selector "p#keyboard-status.sr-only[role=status][aria-live=polite][data-keyboard-target=status][data-turbo-permanent]", visible: :all
  end

  test "a destination the person does not see has no key: no Structure without a current project" do
    shell(entries: ENTRIES.first(2) + [ { section: "Access", items: [ { key: "access", label: "People and access", path: "/users", icon: "users", current: false } ] } ], project: nil, projects: [])

    assert_equal %w[ H P U M ], page.all("dialog a[data-go-key]", visible: :all).map { |link| link["data-go-key"] }
  end

  test "narrow screens get the same navigation in a drawer on the left, opened by a labelled button" do
    shell

    assert_selector "header button[aria-label='Open navigation'][data-action='ui--dialog#open']"
    assert_selector "header dialog.mr-auto nav[aria-label=Navigation] a[data-nav-key=users]", visible: :all
    assert_no_selector "header dialog [data-controller][data-collapsed]", visible: :all
    assert_no_selector "header dialog button[data-action='app-shell#toggle']", visible: :all
  end

  test "the page is the main landmark, reachable by a skip link" do
    shell

    assert_selector "a[href='#main']", text: "Skip to content", visible: :all
    assert_selector "main#main[tabindex='-1'].focus\\:outline-none", text: "Page"
    assert_selector "[data-controller~=app-shell]"
  end

  test "fill makes the page a column that does not scroll and wide drops the width limit" do
    shell(fill: true, wide: true)

    assert_selector "main.flex-col.overflow-hidden > div.flex-1"
    assert_no_selector "main div.max-w-\\[90rem\\]"

    shell
    assert_selector "main.overflow-y-auto > div.max-w-\\[90rem\\]"
  end

  test "bleed runs the page edge to edge: no gutter, no width limit" do
    shell(fill: true, bleed: true)

    assert_selector "main.flex-col.overflow-hidden > div.flex-1"
    assert_no_selector "main.px-6"
    assert_no_selector "main div.max-w-\\[90rem\\]"
  end

  test "the instances of the menus have their own ids" do
    shell

    ids = page.all("[id]", visible: :all).map { |node| node[:id] }
    assert_equal ids.uniq, ids
  end

  test "every icon the shell and the three hosts' catalogs use exists" do
    names = %w[ house folders table rows user-list users-three key envelope-simple clock-counter-clockwise gear user sidebar-simple caret-up-down list x check sign-out
               shield users pulse stack invoice ]

    names.each { |name| assert_includes vc_test_controller.view_context.icon(name), "<svg", name }
  end

  test "preview scenarios render" do
    %w[ default collapsed no_project admin portal dark ].each do |scenario|
      render_preview(scenario, from: AppShellPreview)

      assert Capybara.string(rendered_content).has_selector?("main#main", text: "Page content"), "#{scenario} has no page"
    end
  end

  test "the switcher preview shows its menu open" do
    render_preview("switcher_open", from: AppShellPreview)

    assert Capybara.string(rendered_content).has_selector?("[role=menu][popover=manual]", visible: :all)
  end
end
