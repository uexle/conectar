require "test_helper"

class ChromeHelperTest < ActionView::TestCase
  include StaffHelper
  include TenantHelper
  include DashboardHelper

  # Reads what it is given: `resources` (all when nil).
  Reader = Struct.new(:resources) do
    def allow?(resource, _action, **) = resources.nil? || resources.include?(resource.to_s)
  end

  test "D1 on the tenant: the tables then Structure, the areas of Team, Settings" do
    at "/a"
    nav = shell_navigation(tenant_shell_layout(tenant_catalog), Reader.new(nil), "layouts.tenant_sidebar")

    assert_equal %w[ home projects model_7 models access activity settings ], nav_keys(nav)
    assert_equal [ nil, nil, "Tables", "Team", "Configuration" ], nav[:entries].map { |entry| entry[:section] }
    assert_equal [ "Notes", "Structure", "People and access", "Activity", "Settings" ], nav[:entries].drop(2).flat_map { |entry| entry[:items] }.map { |item| item[:label] }
    assert_equal "/users", item_of(nav, "access")[:path]
    assert_equal "/audit_events", item_of(nav, "activity")[:path]
    assert_equal "users", item_of(nav, "access")[:icon]
  end

  test "an area leads to the first screen the person reads and is gone when she reads none" do
    at "/a"
    nav = shell_navigation(tenant_shell_layout(tenant_catalog), Reader.new(%w[ groups audit ]), "layouts.tenant_sidebar")
    assert_equal "/groups", item_of(nav, "access")[:path]

    nav = shell_navigation(tenant_shell_layout(tenant_catalog), Reader.new(%w[ audit ]), "layouts.tenant_sidebar")
    assert_nil item_of(nav, "access")
    assert_equal [ "Activity" ], nav[:entries].find { |entry| entry[:section] == "Team" }[:items].map { |item| item[:label] }

    nav = shell_navigation(tenant_shell_layout(tenant_catalog), Reader.new([]), "layouts.tenant_sidebar")
    assert_equal %w[ home ], nav_keys(nav), "no empty kicker is left"
    assert_equal [ nil ], nav[:entries].map { |entry| entry[:section] }

    nav = shell_navigation(tenant_shell_layout(tenant_catalog), Reader.new(%w[ projects ]), "layouts.tenant_sidebar")
    assert_equal %w[ home projects ], nav_keys(nav)
  end

  test "an area is the current item on any page of its screens" do
    { "/groups/3/edit" => "access", "/roles" => "access", "/users/4" => "access", "/emails" => "activity", "/a/notes/2" => "model_7",
      "/a/models/1" => "models", "/a" => "home" }.each do |path, key|
      at path
      nav = shell_navigation(tenant_shell_layout(tenant_catalog), Reader.new(nil), "layouts.tenant_sidebar")
      current = nav[:entries].flat_map { |entry| entry[:items] || [ entry[:item] ] }.select { |item| item[:current] }

      assert_equal [ key ], current.map { |item| item[:key] }, path
    end
  end

  test "the palette gets each screen of an area besides its destination, with the area as hint, only if read" do
    at "/a"
    nav = shell_navigation(tenant_shell_layout(tenant_catalog), Reader.new(nil), "layouts.tenant_sidebar")
    assert_equal [ [ "Groups", "/groups", "People and access" ], [ "Roles", "/roles", "People and access" ], [ "Emails", "/emails", "Activity" ] ],
                 nav[:screens].map { |screen| screen.values_at(:label, :path, :hint) }

    nav = shell_navigation(tenant_shell_layout(tenant_catalog), Reader.new(%w[ roles emails audit ]), "layouts.tenant_sidebar")
    assert_equal [ "Emails" ], nav[:screens].map { |screen| screen[:label] }, "Roles is the destination; Groups and Users are not read"
  end

  test "D1 on the admin: Platform and Team, no Configuration while it has no screen" do
    at "/"
    nav = shell_navigation(staff_shell_layout, Reader.new(nil), "layouts.staff_sidebar")

    assert_equal %w[ home organizations access activity ], nav_keys(nav)
    assert_equal [ nil, "Platform", "Team" ], nav[:entries].map { |entry| entry[:section] }
    assert_equal staff_users_path, item_of(nav, "access")[:path]

    nav = shell_navigation(staff_shell_layout, Reader.new(%w[ organizations emails ]), "layouts.staff_sidebar")
    assert_nil item_of(nav, "access")
    assert_equal staff_emails_path, item_of(nav, "activity")[:path]
  end

  test "D1 on the portal: Home, Environment and Plan, without sections nor the account" do
    at "/dashboard"
    nav = shell_navigation(dashboard_shell_layout, Reader.new([]), "layouts.dashboard_sidebar")

    assert_equal %w[ home organization plan ], nav_keys(nav)
    assert nav[:entries].all? { |entry| entry.key?(:item) }
    assert_equal [ "Home", "Environment", "Plan" ], nav[:entries].map { |entry| entry[:item][:label] }
    assert_empty nav[:screens]
  end

  test "the trail names the page as the sidebar does" do
    at "/a/models"
    items = tenant_catalog

    assert_equal [ { label: "Structure" } ], chrome_trail(items, "layouts.tenant_sidebar")
    at "/groups"
    assert_equal [ { label: "Groups" } ], chrome_trail(items, "layouts.tenant_sidebar")
  end

  test "command_attributes declares a palette action, without a key" do
    assert_equal({ data: { command: "New" } }, command_attributes("New"))
    assert_equal({ data: { command: "New", command_keywords: "add create" } }, command_attributes("New", keywords: %w[ add create ]))
    assert_raises(ArgumentError) { command_attributes("") }

    with_icon = view.command_attributes("New", icon: "plus")[:data]
    assert_match(/\A<svg/, with_icon[:command_icon])
    assert_match(/aria-hidden="true"/, with_icon[:command_icon])
  end

  test "a shortcut binds the key: the data the keyboard reads and aria-keyshortcuts" do
    assert_equal({ data: { command: "New", command_shortcut: "N" }, aria: { keyshortcuts: "N" } }, command_attributes("New", shortcut: "N"))
    assert_equal({ data: { command: "New" } }, command_attributes("New", shortcut: ""))
  end

  test "hidden_command declares an action with no control on screen: hidden, not focusable, still with its key" do
    button = Nokogiri::HTML5.fragment(hidden_command("Copy", shortcut: "C", data: { action: "clipboard#copy" })).at("button")

    assert_equal "button", button["type"]
    assert_equal "Copy", button.text
    assert button.key?("hidden")
    assert button.key?("data-command-hidden")
    assert_equal "clipboard#copy", button["data-action"]
    assert_equal [ "Copy", "C", "C" ], %w[ data-command data-command-shortcut aria-keyshortcuts ].map { |name| button[name] }
    assert_includes declared_shortcuts, { keys: "C", label: "Copy" }

    user = Struct.new(:keyboard_shortcuts?).new(false)
    singleton_class.define_method(:current_platform_user) { user }
    button = Nokogiri::HTML5.fragment(hidden_command("Copy", shortcut: "C")).at("button")
    assert_equal [ "Copy", nil, nil ], %w[ data-command data-command-shortcut aria-keyshortcuts ].map { |name| button[name] }
  end

  test "a shortcut is one capital letter, and G starts the go-to sequence" do
    [ "G", "n", "NN", "⌘ S", "/", "1" ].each do |key|
      assert_raises(ArgumentError, key) { command_attributes("New", shortcut: key) }
    end
  end

  test "declared_shortcuts lists the palette's key, then each key the page declared, once" do
    assert_equal [ { keys: "⌘ K", label: "Search or go to…" } ], declared_shortcuts

    command_attributes("New table", shortcut: "N")
    command_attributes("New table", shortcut: "N")
    command_attributes("API reference")
    command_attributes("Edit", shortcut: "E")

    assert_equal [ { keys: "⌘ K", label: "Search or go to…" }, { keys: "N", label: "New table" }, { keys: "E", label: "Edit" } ], declared_shortcuts
  end

  test "with the account's single keys off an action keeps its place, without its key" do
    assert single_keys?
    assert_equal "H", go_key(:home)
    assert_equal "Meta+K Control+K /", palette_keyshortcuts

    user = Struct.new(:keyboard_shortcuts?).new(false)
    singleton_class.define_method(:current_platform_user) { user }

    assert_not single_keys?
    assert_equal({ data: { command: "New" } }, command_attributes("New", shortcut: "N"))
    assert_equal [ { keys: "⌘ K", label: "Search or go to…" } ], declared_shortcuts
    assert_nil go_key(:home)
    assert_equal "Meta+K Control+K", palette_keyshortcuts
    assert_raises(ArgumentError) { command_attributes("New", shortcut: "G") }
  end

  private
  def at(path)
    self.request = ActionDispatch::TestRequest.create("PATH_INFO" => path, "HTTP_HOST" => "x.test")
  end

  def tenant_catalog
    [
      { key: :home, path: "/a", icon: "house" },
      { key: :projects, path: "/projects", icon: "folders", resource: "projects" },
      { key: :models, path: "/a/models", icon: "table", resource: "schema", project: "a" },
      { key: :model_7, path: "/a/notes", icon: "rows", resource: "notes", project: "a", label: "Notes" },
      { key: :users, path: "/users", icon: "user-list", resource: "users" },
      { key: :groups, path: "/groups", icon: "users-three", resource: "groups" },
      { key: :roles, path: "/roles", icon: "key", resource: "roles" },
      { key: :emails, path: "/emails", icon: "envelope-simple", resource: "emails" },
      { key: :audit, path: "/audit_events", icon: "clock-counter-clockwise", resource: "audit" },
      { key: :settings, path: "/settings", icon: "gear", resource: "settings" },
      { key: :account, path: "/account", icon: "user" }
    ]
  end

  def nav_keys(nav) = nav[:entries].flat_map { |entry| entry[:items] || [ entry[:item] ] }.map { |item| item[:key] }

  def item_of(nav, key) = nav[:entries].flat_map { |entry| entry[:items] || [ entry[:item] ] }.find { |item| item[:key] == key }
end
