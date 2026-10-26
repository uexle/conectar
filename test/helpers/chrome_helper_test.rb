require "test_helper"

class ChromeHelperTest < ActionView::TestCase
  include StaffHelper
  include TenantHelper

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

  test "command_attributes declares a palette action" do
    assert_equal({ command: "New" }, command_attributes("New"))
    assert_equal({ command: "New", command_keywords: "add create", command_shortcut: "C" }, command_attributes("New", keywords: %w[ add create ], shortcut: "C"))
    assert_raises(ArgumentError) { command_attributes("") }

    with_icon = view.command_attributes("New", icon: "plus")
    assert_match(/\A<svg/, with_icon[:command_icon])
    assert_match(/aria-hidden="true"/, with_icon[:command_icon])
  end

  private
  def sectioned_items
    [
      { key: :home, path: "/" },
      { key: :models, path: "/a/models", section: :models },
      { key: :users, path: "/users", section: :access }
    ]
  end
end
