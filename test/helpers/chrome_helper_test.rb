require "test_helper"

class ChromeHelperTest < ActionView::TestCase
  include StaffHelper
  include TenantHelper
  include DashboardHelper

  # Reads what it is given: `resources` (all when nil).
  Reader = Struct.new(:resources) do
    def allow?(resource, _action, **) = resources.nil? || resources.include?(resource.to_s)
  end

  attr_writer :host_kind, :sections

  def chrome_host_kind = @host_kind || :tenant
  def chrome_nav_sections = @sections || super
  def cookies = @cookies ||= {}

  test "groups contiguous items of a section and leaves the rest alone" do
    items = [
      { key: :home, path: "/" },
      { key: :models, path: "/a/models", section: :models },
      { key: :model_1, path: "/a/notes", section: :models },
      { key: :users, path: "/users", section: :access },
      { key: :account, path: "/account", section: :settings }
    ]

    entries = chrome_nav_entries(items, nil)

    assert_equal [ nil, :models, :access, :settings ], entries.map { |entry| entry[:section] }
    assert_equal %i[ models model_1 ], entries.second[:items].map { |item| item[:key] }
    assert_equal :home, entries.first[:item][:key]
  end

  test "every tenant and admin section is collapsible and open by default" do
    [ :tenant, :admin ].each do |kind|
      self.host_kind = kind
      sections = chrome_nav_sections

      assert_not_empty sections, kind
      sections.each do |key, config|
        assert config[:collapsible], "#{kind} #{key} should be collapsible"
        assert config[:default_open], "#{kind} #{key} should start open"
      end
    end
  end

  test "shell entries put the items under their section label and flag the page" do
    items = [
      { key: :home, path: "/a", icon: "house" },
      { key: :models, path: "/a/models", icon: "stack", section: :models },
      { key: :model_1, path: "/a/notes", icon: "stack-simple", label: "Notes", section: :models },
      { key: :users, path: "/users", icon: "user-list", section: :access }
    ]
    self.request = ActionDispatch::TestRequest.create("PATH_INFO" => "/a/notes/12", "HTTP_HOST" => "x.test")

    entries = chrome_shell_entries(items, "layouts.tenant_sidebar")

    assert_equal [ nil, "Tables", "Access" ], entries.map { |entry| entry[:section] }
    assert_equal({ key: "home", label: "Home", path: "/a", icon: "house", current: false }, entries.first[:item])
    assert_equal [ "Tables", "Notes" ], entries.second[:items].map { |item| item[:label] }
    assert_equal [ false, true ], entries.second[:items].map { |item| item[:current] }
    assert_equal [ false ], entries.third[:items].map { |item| item[:current] }
  end

  test "a static section stays open whatever the cookie says" do
    self.sections = { models: { collapsible: true, default_open: true }, access: { collapsible: false } }
    cookies[:chrome_nav_sections] = { models: false, access: false }.to_json

    entries = chrome_nav_entries(sectioned_items, nil)

    assert_not entries.find { |entry| entry[:section] == :models }[:open]
    assert entries.find { |entry| entry[:section] == :access }[:open], "a static section ignores the cookie"
  end

  test "follows the cookie for the sections the person toggled" do
    cookies[:chrome_nav_sections] = { models: false }.to_json

    entries = chrome_nav_entries(sectioned_items, nil)

    assert_not entries.find { |entry| entry[:section] == :models }[:open]
    assert entries.find { |entry| entry[:section] == :access }[:open]
  end

  test "opens a closed section that holds the active item without touching the cookie" do
    cookies[:chrome_nav_sections] = { models: false }.to_json
    items = sectioned_items

    entries = chrome_nav_entries(items, items.second)

    assert entries.find { |entry| entry[:section] == :models }[:open]
    assert_equal({ models: false }.to_json, cookies[:chrome_nav_sections])
  end

  test "ignores a broken or odd cookie" do
    [ "{", "[]", "null", '{"models":"no"}', '{"unknown":false}' ].each do |raw|
      cookies[:chrome_nav_sections] = raw
      entries = chrome_nav_entries(sectioned_items, nil)

      assert entries.find { |entry| entry[:section] == :models }[:open], "#{raw} should fall back to the default"
    end
  end

  test "the portal has no sections" do
    self.host_kind = :apex
    entries = chrome_nav_entries(sectioned_items, nil)

    assert_empty chrome_nav_sections
    assert entries.all? { |entry| entry.key?(:item) }
  end

  test "a section whose members are all hidden is not built" do
    entries = chrome_nav_entries([ { key: :home, path: "/" }, { key: :account, path: "/account" } ], nil)

    assert_equal [ nil, nil ], entries.map { |entry| entry[:section] }
  end

  test "every catalog item sits in a section of its host, except Home and Projects" do
    { tenant: [ tenant_nav_catalog, tenant_nav_sections, %i[ home projects ] ],
      admin: [ staff_nav_catalog, staff_nav_sections, %i[ home ] ] }.each do |kind, (catalog, sections, loose)|
      catalog.each do |item|
        if loose.include?(item[:key])
          assert_nil item[:section], "#{kind} #{item[:key]} stays outside every section"
        else
          assert_includes sections.keys, item[:section], "#{kind} #{item[:key]} needs a section (legacy-shell.md § Secções da sidebar)"
        end
      end
    end
  end

  test "section icons exist as phosphor duotone files" do
    [ tenant_nav_sections, staff_nav_sections ].each do |sections|
      sections.each_value do |section|
        assert Rails.root.join("app/assets/svg/icons/phosphor/duotone/#{section[:icon]}.svg").file?, "#{section[:icon]} is missing"
      end
    end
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
    self.host_kind = :admin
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
    self.host_kind = :apex
    at "/dashboard"
    nav = shell_navigation(dashboard_shell_layout, Reader.new([]), "layouts.dashboard_sidebar")

    assert_equal %w[ home organization plan ], nav_keys(nav)
    assert nav[:entries].all? { |entry| entry.key?(:item) }
    assert_equal [ "Home", "Environment", "Plan" ], nav[:entries].map { |entry| entry[:item][:label] }
    assert_empty nav[:screens]
  end

  test "the trail names the page as the new sidebar does only when asked" do
    at "/a/models"
    items = tenant_catalog

    assert_equal [ { label: "Structure" } ], chrome_trail(items, shell: true)
    assert_equal [ { label: "Tables" } ], chrome_trail(items)
    at "/groups"
    assert_equal [ { label: "Groups" } ], chrome_trail(items, shell: true)
  end

  test "the legacy catalogs keep their items" do
    assert_equal %i[ home organizations users groups roles emails audit account ], staff_nav_catalog.map { |item| item[:key] }
    assert_equal %i[ home organization plan account ], dashboard_nav_catalog.map { |item| item[:key] }
  end

  test "command_attributes declares a palette action" do
    assert_equal({ command: "New" }, command_attributes("New"))
    assert_equal({ command: "New", command_keywords: "add create", command_shortcut: "C" }, command_attributes("New", keywords: %w[ add create ], shortcut: "C"))
    assert_raises(ArgumentError) { command_attributes("") }

    with_icon = view.command_attributes("New", icon: "plus")
    assert_match(/\A<svg/, with_icon[:command_icon])
    assert_match(/aria-hidden="true"/, with_icon[:command_icon])
  end

  private
  def at(path)
    self.request = ActionDispatch::TestRequest.create("PATH_INFO" => path, "HTTP_HOST" => "x.test")
  end

  def tenant_catalog
    [
      { key: :home, path: "/a", icon: "house" },
      { key: :projects, path: "/projects", icon: "folders", resource: "projects" },
      { key: :models, path: "/a/models", icon: "table", resource: "schema", project: "a", section: :models },
      { key: :model_7, path: "/a/notes", icon: "rows", resource: "notes", project: "a", label: "Notes", section: :models },
      { key: :users, path: "/users", icon: "user-list", resource: "users", section: :access },
      { key: :groups, path: "/groups", icon: "users-three", resource: "groups", section: :access },
      { key: :roles, path: "/roles", icon: "key", resource: "roles", section: :access },
      { key: :emails, path: "/emails", icon: "envelope-simple", resource: "emails", section: :activity },
      { key: :audit, path: "/audit_events", icon: "clock-counter-clockwise", resource: "audit", section: :activity },
      { key: :settings, path: "/settings", icon: "gear", resource: "settings", section: :settings },
      { key: :account, path: "/account", icon: "user", section: :settings }
    ]
  end

  def nav_keys(nav) = nav[:entries].flat_map { |entry| entry[:items] || [ entry[:item] ] }.map { |item| item[:key] }

  def item_of(nav, key) = nav[:entries].flat_map { |entry| entry[:items] || [ entry[:item] ] }.find { |item| item[:key] == key }

  def sectioned_items
    [
      { key: :home, path: "/" },
      { key: :models, path: "/a/models", section: :models },
      { key: :users, path: "/users", section: :access }
    ]
  end
end
