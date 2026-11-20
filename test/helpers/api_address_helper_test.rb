require "test_helper"

class ApiAddressHelperTest < ActionView::TestCase
  include ChromeHelper

  # The view's tenant user: with or without the api permission; nil off the tenant (no such helper there).
  attr_accessor :tenant_user

  setup do
    self.tenant_user = Struct.new(:api) { def allow?(resource, action, project:) = api && [ resource, action, project ] == [ :api, :read, "*" ] }.new(true)
    singleton_class.define_method(:current_tenant_user) { tenant_user }
    request.host = "acme.conectar.localhost"
  end

  test "the address is absolute on the request's origin" do
    assert_equal "http://acme.conectar.localhost/api/users", api_address("/api/users")
    assert_equal "http://acme.conectar.localhost/api/projects/crm/notes/7", api_address("/api/projects/crm/notes/7")
  end

  test "a grid's address carries its query and nothing else" do
    listing = Formable::Listing.for(Platform::Organization, ActionController::Parameters.new(
      q: "ac", filter: { status: %w[ error bogus ], plan: %w[ test ] }, sort: "name", dir: "desc", page: "2", record: "3", edit: "1"))

    address = api_address("/api/projects/crm/notes", listing:)

    assert_equal "http://acme.conectar.localhost/api/projects/crm/notes?dir=desc&filter%5Bstatus%5D%5B%5D=error&q=ac&sort=name", address
    assert_equal "http://acme.conectar.localhost/api/projects/crm/notes", api_address("/api/projects/crm/notes", listing: Formable::Listing.for(Platform::Organization, { page: "2" }))
  end

  test "no address without the api permission nor off the tenant" do
    tenant_user.api = false
    assert_nil api_address("/api/users")
    assert_nil copy_api_address("/api/users")

    self.tenant_user = nil
    assert_nil api_address("/api/users")
  end

  test "the copy action has no button on screen: a hidden command that declares C, with both toasts" do
    render html: copy_api_address("/api/account", html: { class: "xl:hidden" })

    assert_select "span.xl\\:hidden[data-controller=clipboard][data-clipboard-text-value=?]", "http://acme.conectar.localhost/api/account" do
      assert_select "button[hidden][data-command-hidden][data-command='Copy the API address'][data-command-shortcut=C][aria-keyshortcuts=C][data-action='clipboard#copy']", text: "Copy the API address"
      assert_select "[data-command]:not([hidden]), [role=tooltip]", false
      assert_select "template[data-clipboard-target=copiedToast]", 1
      assert_select "template[data-clipboard-target=failedToast]", 1
    end
    assert_includes rendered, "API address copied"
    assert_includes rendered, "Couldn&#39;t copy the address"
  end
end
