require "application_system_test_case"

# The API reference of a table in the tenant shell (#516): reached from the top bar, the palette and
# the record page; the same guide components as /docs over the person's Api::Description.
class TenantApiReferenceTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @project, @record = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      customers = project.models.create!(name: "Customer", identifier: "customers")
      assert customers.publish_later
      customers.apply_publication!
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true)
      model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
      assert model.publish_later
      model.apply_publication!
      [ project, Organizations::Model::Entry.for(model.reload).create!(title: "Alpha") ]
    end
  end

  teardown do
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "from the grid's API link: switch scheme and language, mark a key, go to another table" do
    sign_in_tenant
    page.current_window.resize_to(1440, 900)
    visit tenant_records_path(@project, "notes")

    click_js "a[data-command='API reference']"
    assert_current_path tenant_api_reference_path(@project, "notes")
    assert_selector "h1", text: "List Note"
    assert_selector "a", text: "Records"

    within "#request" do
      assert_text "Authorization: Bearer $TOKEN"
      assert_text "/api/projects/#{@project.identifier}/notes?filter[status][]=open&page=1"
      click_js "[role=tab]", text: "Basic"
      assert_text '-u "$EMAIL:$PASSWORD"'
      click_js "[role=tab]", text: "Python"
      assert_text "auth=(email, password)"
    end

    click_js "#fields button[data-key=title]"
    assert_selector "#response [data-field-key=title][data-marked]", visible: true

    click_js "nav[aria-label='Guide sections'] a", text: "Customer"
    assert_current_path tenant_api_reference_path(@project, "customers")
    assert_selector "h1", text: "List Customer"

    click_js "a", text: "Records", exact_text: true
    assert_current_path tenant_records_path(@project, "customers")
  end

  test "the palette and the record page open the reference" do
    sign_in_tenant
    visit tenant_records_path(@project, "notes")

    shortcut
    type "api ref"
    assert_selector "[role=group] [role=option]", text: "API reference"
    key "Enter"
    assert_current_path tenant_api_reference_path(@project, "notes")

    visit tenant_record_path(@project, "notes", @record.id)
    click_js "a[data-command='API reference']"
    assert_current_path tenant_api_reference_path(@project, "notes", section: "records-show")
    assert_selector "h1", text: "Get a record of Note"
  end

  test "at 375 px: no page scroll, the sections in On this page, the fields below the examples" do
    sign_in_tenant
    page.current_window.resize_to(375, 812)
    visit tenant_api_reference_path(@project, "notes", section: "records-create")

    assert_selector "h1", text: "Create a record in Note"
    assert_operator evaluate_script("document.documentElement.scrollWidth"), :<=, 375
    assert_no_selector "nav input[type=search]", visible: true
    select "Note · Get one", from: "On this page"
    assert_current_path tenant_api_reference_path(@project, "notes", section: "records-show")
    assert_selector "h1", text: "Get a record of Note"
    assert_operator evaluate_script("document.documentElement.scrollWidth"), :<=, 375
  end

  test "the search announces the sections left, other tables included, and On this page waits for Enter at 375" do
    sign_in_tenant
    page.current_window.resize_to(1440, 900)
    visit tenant_api_reference_path(@project, "notes")

    within "nav[aria-label='Guide sections']" do
      status = "p[role=status][aria-live=polite]"
      find("input[type=search]").set("custom")
      assert_link "Customer"
      assert_selector status, visible: :all, exact_text: "1 section"
      find("input[type=search]").set("zzz")
      assert_selector status, visible: :all, exact_text: "No matches"
    end

    page.current_window.resize_to(375, 812)
    visit tenant_api_reference_path(@project, "notes")
    select = find("select", id: /-select\z/)
    options = select.all("option").map(&:value)
    second = options[options.index(select.value) + 1]
    select.send_keys(:down)
    assert_equal second, select.value
    sleep 0.3
    assert_current_path tenant_api_reference_path(@project, "notes")
    select.send_keys(:enter)
    assert_current_path second
  end

  test "the API button matches its neighbour and the reference's button keeps the same box, at 1440 and 375" do
    sign_in_tenant
    # The visible control of a top bar tool (the track of Data | Structure, or the button): [ middle, height ].
    box = ->(tool) do
      page.evaluate_script(<<~JS)
        (() => {
          const link = [ ...document.querySelector("header span[class*='shell-#{tool}']").querySelectorAll("a") ].find((n) => n.getBoundingClientRect().height > 0);
          const r = (link.closest("[class*='rounded-ui-lg']") || link).getBoundingClientRect();
          return [ r.top + r.height / 2, r.height ].map(Math.round);
        })()
      JS
    end

    [ 1440, 375 ].each do |width|
      page.current_window.resize_to(width, 900)
      visit tenant_records_path(@project, "notes")
      assert_selector "a[data-command='API reference']"
      assert_equal box.("modes"), box.("api"), "API is not the box of Data | Structure at #{width}"
      records_box = box.("api")

      click_js "a[data-command='API reference']"
      assert_selector "h1", text: "List Note"
      assert_equal records_box, box.("api"), "the reference's button changed box at #{width}"
    end
  end

  test "the API button swaps without a size animation of its transition group" do
    sign_in_tenant
    page.current_window.resize_to(1440, 900)
    visit tenant_records_path(@project, "notes")
    assert_selector "a[data-command='API reference']"

    # Records to the reference changes the label's width (API to Records). A group animation would stretch the
    # new picture, so no animation may run on the shell-api group while others (the page) do.
    page.execute_script(<<~JS)
      window.__vt = new Set()
      const end = performance.now() + 900
      const tick = () => {
        document.documentElement.getAnimations({ subtree: true }).forEach((a) => {
          const p = a.effect && a.effect.pseudoElement
          if (p && p.startsWith("::view-transition")) window.__vt.add(p)
        })
        if (performance.now() < end) requestAnimationFrame(tick)
      }
      requestAnimationFrame(tick)
    JS
    click_js "a[data-command='API reference']"
    assert_selector "h1", text: "List Note"
    sleep 1
    seen = page.evaluate_script("Array.from(window.__vt)")

    assert_includes seen, "::view-transition-new(shell-page)", "the recorder saw no view transition: #{seen.inspect}"
    assert_empty seen.grep(/shell-api/), "the API button animates in the transition: #{seen.grep(/shell-api/).inspect}"
  end

  private

  def shortcut
    page.execute_script("window.dispatchEvent(new KeyboardEvent('keydown', { key: 'k', ctrlKey: true, bubbles: true, cancelable: true }))")
  end

  def key(name)
    page.execute_script("(document.activeElement || document.body).dispatchEvent(new KeyboardEvent('keydown', { key: arguments[0], bubbles: true, cancelable: true }))", name)
  end

  def type(text)
    page.execute_script("const field = document.activeElement; field.value = arguments[0]; field.dispatchEvent(new Event('input', { bubbles: true }))", text)
  end
end
