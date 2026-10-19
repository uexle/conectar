require "test_helper"

class ChromeHelperTest < ActionView::TestCase
  include TenantHelper

  attr_writer :host_kind

  def chrome_host_kind = @host_kind || :tenant
  def cookies = @cookies ||= {}

  test "groups contiguous items of a section and leaves the rest alone" do
    items = [
      { key: :home, path: "/" },
      { key: :models, path: "/a/models", section: :models },
      { key: :model_1, path: "/a/notes", section: :models },
      { key: :users, path: "/users", section: :access },
      { key: :account, path: "/account" }
    ]

    entries = chrome_nav_entries(items, nil)

    assert_equal [ nil, :models, :access, nil ], entries.map { |entry| entry[:section] }
    assert_equal %i[ models model_1 ], entries.second[:items].map { |item| item[:key] }
    assert_equal :home, entries.first[:item][:key]
  end

  test "opens collapsible sections by default and static sections always" do
    entries = chrome_nav_entries(sectioned_items, nil)

    assert entries.find { |entry| entry[:section] == :models }[:open]
    assert entries.find { |entry| entry[:section] == :access }[:open]
  end

  test "follows the cookie for the sections the person toggled" do
    cookies[:chrome_nav_sections] = { models: false, access: false }.to_json

    entries = chrome_nav_entries(sectioned_items, nil)

    assert_not entries.find { |entry| entry[:section] == :models }[:open]
    assert entries.find { |entry| entry[:section] == :access }[:open], "a static section ignores the cookie"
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

  test "has no section outside the tenant" do
    self.host_kind = :admin
    entries = chrome_nav_entries(sectioned_items, nil)

    assert entries.all? { |entry| entry.key?(:item) }
  end

  test "a section whose members are all hidden is not built" do
    entries = chrome_nav_entries([ { key: :home, path: "/" }, { key: :account, path: "/account" } ], nil)

    assert_equal [ nil, nil ], entries.map { |entry| entry[:section] }
  end

  test "section icons exist as phosphor duotone files" do
    tenant_nav_sections.each_value do |section|
      next unless section[:icon]

      assert Rails.root.join("app/assets/svg/icons/phosphor/duotone/#{section[:icon]}.svg").file?, "#{section[:icon]} is missing"
    end
    assert Rails.root.join("app/assets/svg/icons/phosphor/duotone/caret-right.svg").file?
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
