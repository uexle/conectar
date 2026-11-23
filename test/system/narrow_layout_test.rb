require "application_system_test_case"

# The narrow-screen rules of style.md § Painéis, diálogos e faixas, at 390 px (and the viewport matrix of its tables): the actions that sit on the
# right on desktop stay on the right (never on the left, centred or full width), switches line up on the
# right edge, no page scrolls sideways, and the title's block keeps 24 px above the content.
class NarrowLayoutTest < ApplicationSystemTestCase
  self.use_transactional_tests = false
  VIEWPORTS = [ 375, 768, 1024, 1280, 1440 ].freeze

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
  end

  teardown do
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "editor actions, section footers, dialog footers and switches stay on the right at 390 px" do
    project, record = Tenancy::Record.with_tenant("acme") do
      model = Organizations::Project.order(:id).first.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.publish_later
      model.apply_publication!
      [ model.project, Organizations::Model::Entry.for(model.reload).create!(title: "A note with a title long enough to wrap") ]
    end
    role = Tenancy::Record.with_tenant("acme") { Organizations::Role.order(:id).last }
    sign_in_tenant
    page.current_window.resize_to(390, 844)

    visit edit_tenant_record_path(project, "notes", record.id)
    assert_actions_on_the_right "section[aria-labelledby=record-page-title] header", "Save"

    visit edit_tenant_role_path(role)
    assert_actions_on_the_right "#role-form > header", "Save"

    visit tenant_account_path
    assert_actions_on_the_right "section[aria-labelledby$=-title] > footer", "Save profile"

    visit tenant_settings_path
    switches = evaluate_script("[...document.querySelectorAll('input[role=switch]')].map(s => Math.round(s.getBoundingClientRect().right))")
    assert_operator switches.size, :>=, 2
    assert_equal 1, switches.uniq.size, "the switches share one right edge"
    row = evaluate_script("document.querySelector('input[role=switch]').closest('label').parentElement.getBoundingClientRect().right")
    assert_in_delta row, switches.first, 1, "the switch sits on the right edge of its row"
    assert_no_sideways_scroll

    visit tenant_users_path
    activate "Add person"
    assert_actions_on_the_right "dialog[open] div.justify-end.border-t", "Add person"
  end

  test "tenant: the title sits 16 px in and 24 px under the top bar at 375 px, and the account reads as tabs" do
    sign_in_tenant
    page.current_window.resize_to(375, 812)
    # The home's search field sits 12 px under its title, as in the canvas; the content follows it.
    assert_gutter tenant_root_path, gap: 12
    [ tenant_users_path, tenant_account_path, tenant_settings_path ].each { |path| assert_gutter path }

    visit tenant_account_path
    assert_selector "#account-profile", visible: true
    assert_no_selector "#account-security", visible: true
    press "Security"
    assert_selector "nav a[aria-current=page]", text: "Security"
    assert_selector "#account-security", visible: true
    assert_no_selector "#account-profile", visible: true
    within("#account-password") { assert_selector "button[type=submit]", text: "Change password", visible: true }
  end

  test "tenant home at 375 px: the first step's action is an icon button of 44 px, and the Team header is as tall as its button" do
    sign_in_tenant
    page.current_window.resize_to(375, 812)
    visit tenant_root_path

    action = "#home-first-steps li[aria-current=step] a[aria-label]"
    assert_selector action, visible: true
    box = evaluate_script("(() => { const r = document.querySelector(#{action.to_json}).getBoundingClientRect(); return [Math.round(r.width), Math.round(r.height)] })()")
    assert_equal [ 44, 44 ], box, "the action is a 44 px square"
    assert_equal "", find(action).text.strip, "no visible label on the narrow screen"
    assert_no_selector "#home-first-steps li[aria-current=step] a:not([aria-label])", visible: true

    heights = evaluate_script(<<~JS.gsub("\n", " "))
      (() => {
        const header = document.querySelector("#home-team section > div");
        const button = header.lastElementChild.getBoundingClientRect();
        const text = header.firstElementChild.getBoundingClientRect();
        return [Math.round(text.height), Math.round(button.height)];
      })()
    JS
    add = "#home-team a[aria-label='Add person']"
    assert_selector add, visible: true
    assert_equal [ 44, 44 ], evaluate_script("(() => { const r = document.querySelector(#{add.to_json}).getBoundingClientRect(); return [Math.round(r.width), Math.round(r.height)] })()"), "Add person is a 44 px square"
    assert_equal "", find(add).text.strip
    assert_operator heights.first, :>=, 40, "the Team header has its subtitle"
    assert_in_delta heights.last, heights.first, 4, "the header is about as tall as the button on its right"
    assert_no_sideways_scroll
  end

  test "tenant home at 375 px: project and table rows are 56 to 64 px tall" do
    Tenancy::Record.with_tenant("acme") do
      model = Organizations::Project.order(:id).first.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.publish_later
      model.apply_publication!
    end
    sign_in_tenant
    page.current_window.resize_to(375, 812)

    visit tenant_root_path
    assert_selector "#home-tables li"
    assert_row_heights "#home-tables li"

    Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Second") }
    visit tenant_root_path
    assert_selector "#home-projects li", minimum: 2
    assert_row_heights "#home-projects li"
  end

  test "project home at 375 px: attention first, table rows of 56 to 64 px, header and row actions as 44 px icons" do
    project = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.publish_later
      model.apply_publication!
      project.models.create!(name: "Returns", identifier: "returns")
      project.models.create!(name: "Suppliers", identifier: "suppliers")
        .update_columns(publication_status: "error", publication_error: "The field CNPJ has repeated values and cannot become unique. Nothing changed in the table.")
      project
    end
    sign_in_tenant
    page.current_window.resize_to(375, 812)
    visit tenant_project_path(project)

    blocks = evaluate_script("[...document.querySelectorAll('#project-home > div > [id^=project-]')].map(b => b.id)")
    assert_equal "project-attention", blocks.first, "attention comes first"
    assert_selector "#project-tables li", count: 3
    assert_row_heights "#project-tables li"
    [ "#project-tables a[aria-label='New table']", "#project-tables li a[aria-label='New record in Note']" ].each do |action|
      assert_selector action, visible: true
      assert_equal [ 44, 44 ], evaluate_script("(() => { const r = document.querySelector(#{action.to_json}).getBoundingClientRect(); return [Math.round(r.width), Math.round(r.height)] })()"), "#{action} is a 44 px square"
      assert_equal "", find(action).text.strip
    end
    assert_no_selector "#project-tables a", text: "Open Structure", visible: true
    edges = evaluate_script("[...document.querySelectorAll('#project-publication a, #project-publication button')].map(b => Math.round(b.getBoundingClientRect().right))")
    assert_equal 2, edges.size
    assert edges.all? { |right| right <= 375 - 16 }, "the publication's actions fit the width, got #{edges}"
    assert_no_sideways_scroll
  end

  test "portal: the title sits 16 px in and 24 px under the top bar at 375 px, Open on the name's line" do
    on_host "conectar.localhost"
    visit login_path
    fill_labeled "Email", with: platform_users(:one).email
    fill_labeled "Password", with: "password"
    activate "Log in"
    assert_no_current_path login_path
    page.current_window.resize_to(375, 812)
    [ dashboard_path, account_path, organization_path ].each { |path| assert_gutter path }
    VIEWPORTS.each do |width|
      page.current_window.resize_to(width, 900)
      [ account_path, organization_path ].each do |path|
        visit path
        assert_selector "main h1"
        assert_no_sideways_scroll
      end
    end
    page.current_window.resize_to(375, 812)
    visit organization_path
    open_box = evaluate_script("(() => { const a = document.getElementById('environment-open').getBoundingClientRect(), h = document.querySelector('main h1').getBoundingClientRect(); return { top: a.top < h.bottom && a.bottom > h.top, right: Math.round(window.innerWidth - a.right) }; })()")
    assert open_box["top"], "Open sits on the line of the name"
    assert_equal 16, open_box["right"], "Open ends at the gutter"
  end

  test "admin: the organizations read in two lines at 375 px and no width scrolls sideways" do
    on_host "admin.conectar.localhost"
    visit staff_login_path
    fill_labeled "Email", with: platform_users(:staff).email
    fill_labeled "Password", with: "password"
    activate "Log in"
    assert_no_current_path staff_login_path
    VIEWPORTS.each do |width|
      page.current_window.resize_to(width, 900)
      visit staff_organizations_path
      assert_selector "table tr[data-record-id]"
      if width < 640
        assert_no_selector "table thead", visible: true
        assert evaluate_script("(() => { const card = document.querySelector('table').parentElement; return card.scrollWidth <= card.clientWidth })()"), "the card scrolls sideways at #{width}"
        row = find("tr[data-record-id]", match: :first)
        assert_operator evaluate_script("(() => { const cells = [...arguments[0].cells].filter(c => c.offsetParent); return Math.round(cells[1].getBoundingClientRect().top - cells[0].getBoundingClientRect().bottom) })()", row), :>=, 0, "the status sits under the name"
        tap_row row
        assert_selector "turbo-frame#record_panel h2", text: "Acme"
      elsif width == 768
        assert_selector "table thead th", visible: true
      end
      assert_no_sideways_scroll
    end
  end

  test "admin: the title sits 16 px in and 24 px under the top bar at 375 px, the organization reads as tabs" do
    on_host "admin.conectar.localhost"
    visit staff_login_path
    fill_labeled "Email", with: platform_users(:staff).email
    fill_labeled "Password", with: "password"
    activate "Log in"
    assert_no_current_path staff_login_path
    page.current_window.resize_to(375, 812)
    # The home header's next sibling is its palette field, 12 px below the greeting.
    assert_gutter staff_root_path, gap: 12
    [ staff_organizations_path, staff_account_path ].each { |path| assert_gutter path }
    organization = Platform::Organization.find_by!(slug: "acme")
    visit staff_organization_path(organization)
    assert_selector "main h2", text: "Acme"
    press "Audit"
    assert_selector "#audit-timeline", visible: true
    assert_no_sideways_scroll
  end

  # style.md § Painéis: the panel is the screen below lg, 480 over the list from lg (the list keeps its
  # width) and beside it from xl; tabs where the panel or the page has no room for its sections.
  test "tenant: panels, section tabs and lists at 375, 768, 1024, 1280 and 1440" do
    project, record = Tenancy::Record.with_tenant("acme") do
      model = Organizations::Project.order(:id).first.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.publish_later
      model.apply_publication!
      [ model.project, Organizations::Model::Entry.for(model.reload).create!(title: "A note") ]
    end
    ada, grace = Tenancy::Record.with_tenant("acme") do
      [ Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-layout@example.com", password: "password"),
        Organizations::User.create!(first_name: "Grace", last_name: "Hopper", email: "grace-layout@example.com", password: "password") ]
    end
    sign_in_tenant

    VIEWPORTS.each do |width|
      page.current_window.resize_to(width, 900)
      visit tenant_users_path
      assert_selector "table[aria-label='People and access']"
      closed = list_width
      [ tenant_users_path(record: ada.id), tenant_records_path(project, "notes", record: record.id) ].each do |path|
        visit path
        assert_selector "[data-record-panel-target=panel] h2", visible: true
        box = panel_box
        if width < 1024
          assert_equal width, box["frame"], "#{path}: the panel takes the screen at #{width}"
          assert_equal(width < 640 ? 16 : 20, box["title"], "#{path}: the title 16 px in below sm, 20 from it, at #{width}")
        else
          assert_equal 480, box["frame"], "#{path}: the panel is 480 at #{width}"
          assert_equal 0, box["right"], "#{path}: the panel sits on the right edge at #{width}"
          assert_equal 20, box["title"], "#{path}: the title 20 px in at #{width}"
        end
        if width == 1024
          assert_equal closed, box["list"], "#{path}: the list keeps its width under the panel at 1024" if path.start_with?("/users")
          assert_operator box["left"], :<, box["list_right"], "#{path}: the panel floats over the list at 1024"
        elsif width >= 1280
          assert_operator box["left"], :>=, box["list_right"], "#{path}: the panel sits beside the list at #{width}"
          assert_operator box["list"], :>=, 560, "#{path}: the list keeps 560 px at #{width}"
        end
        assert_no_sideways_scroll
      end

      visit tenant_users_path(record: ada.id)
      sheet_tabs = "turbo-frame#record_panel nav[aria-label='Sections of Ada Lovelace']"
      width < 1024 ? assert_selector(sheet_tabs, visible: true) : assert_no_selector(sheet_tabs, visible: true)

      [ tenant_account_path, tenant_settings_path ].each do |path|
        visit path
        assert_selector "main h1"
        current, other = path == tenant_account_path ? %w[ account-profile account-security ] : %w[ settings-environment settings-api ]
        assert_selector "##{current}", visible: true
        width >= 1280 ? assert_selector("##{other}", visible: true) : assert_no_selector("##{other}", visible: true)
        if width >= 1280
          assert_selector "nav > p", text: /on this page/i, visible: true
          assert_no_selector "main div.xl\\:hidden nav", visible: true
        else
          assert_no_selector "nav > p", text: /on this page/i, visible: true
          assert_selector "main div.xl\\:hidden nav a[aria-current=page]", visible: true
        end
        assert_no_sideways_scroll
      end

      visit tenant_user_path(ada)
      assert_selector "h2#detail-panel-title", text: "Ada Lovelace"
      page_tabs = "main div.xl\\:hidden nav[aria-label='Sections of Ada Lovelace']"
      if width < 1280
        assert_selector page_tabs, visible: true
        assert_equal 1, all("main section[aria-labelledby^=detail-section-]", visible: true).size, "the person's page shows one section at #{width}"
      else
        assert_no_selector page_tabs, visible: true
        assert_selector "main nav.sticky a[href='#detail-access']", visible: true
        assert_selector "main aside[aria-label='Page context']", visible: true
        click_js "main nav.sticky a[href='#detail-sign-in']"
        assert_selector "main nav.sticky a[href='#detail-sign-in'][aria-current=location]"
        assert_equal "detail-sign-in", evaluate_script("document.activeElement.id")
      end
      assert_no_sideways_scroll
    end

    # The two-line list at 375: no sideways scroll in the page or the card; tapping a row opens the sheet.
    page.current_window.resize_to(375, 812)
    visit tenant_users_path
    assert_no_selector "table[aria-label='People and access'] thead", visible: true
    assert evaluate_script("(() => { const card = document.querySelector('table').parentElement; return card.scrollWidth <= card.clientWidth })()"), "the list's card scrolls sideways"
    row = find("tr[data-record-id='#{grace.id}']")
    second = evaluate_script("(() => { const tr = arguments[0], cells = [...tr.cells].filter(c => c.offsetParent); return Math.round(cells[1].getBoundingClientRect().top - cells[0].getBoundingClientRect().bottom) })()", row)
    assert_operator second, :>=, 0, "the groups sit under the name"
    tap_row row
    assert_selector "turbo-frame#record_panel h2", text: "Grace Hopper"

    assert_selector "turbo-frame#record_panel[role=dialog][aria-modal=true]"
    page.driver.browser.action.send_keys(:tab).perform
    assert evaluate_script("!!document.activeElement.closest('turbo-frame#record_panel')"), "Tab stays in the full-screen panel"

    # ↑ ↓, Esc and the focus on the title in the floating panel at 1024.
    page.current_window.resize_to(1024, 900)
    visit tenant_users_path
    loading_panel { activate "Ada Lovelace" }
    assert_selector "turbo-frame#record_panel h2", text: "Ada Lovelace"
    assert_equal "detail-panel-title", evaluate_script("document.activeElement.id"), "the focus goes to the title"
    order = all("tr[data-record-id]").map { |tr| tr["data-record-id"] }
    following = order[order.index(ada.id.to_s) + 1]
    native_keys(:down)
    assert_selector "turbo-frame#record_panel [data-record-id='#{following}']"
    native_keys(:up)
    assert_selector "turbo-frame#record_panel h2", text: "Ada Lovelace"
    native_keys(:escape)
    assert_no_selector "turbo-frame#record_panel [data-record-panel-target=panel]"
    assert_no_current_path(/record=/)
  end

  test "admin: the role editor reads as toggles at 390 px and saves what was toggled" do
    role = Platform::Role.create!(name: "Auditor")
    on_host "admin.conectar.localhost"
    visit staff_login_path
    fill_labeled "Email", with: platform_users(:staff).email
    fill_labeled "Password", with: "password"
    activate "Log in"
    assert_no_current_path staff_login_path
    page.current_window.resize_to(390, 844)
    visit edit_staff_role_path(role)
    assert_no_selector "section[data-card] thead"
    assert_no_selector "section[data-card] select"
    page.execute_script("arguments[0].click()", find("tr[data-key=audit] label", text: "See"))
    assert_selector "tr[data-key=audit] input[type=checkbox]:checked", visible: :all
    assert_no_sideways_scroll
    submit_form "Save"
    assert_no_current_path edit_staff_role_path(role)
    assert role.reload.permissions.exists?(resource: "audit", action: "read")
  end

  test "public frame at 375 px: a 56 px bar with no hairlines, the footer in two columns and 44 px preference targets" do
    on_host "conectar.localhost"
    page.current_window.resize_to(375, 812)

    %w[token records-list].each do |section|
      visit "/docs/#{section}"
      frame = evaluate_script(<<~JS)
        (() => { const bar = document.querySelector("body > div > header > div"), main = document.querySelector("main"), style = getComputedStyle(main);
          const columns = [ ...document.querySelectorAll("footer h2") ].map((h) => Math.round(h.getBoundingClientRect().left));
          const touch = [ ...document.querySelectorAll("footer form button") ].filter((b) => b.getClientRects().length).map((b) => {
            const r = b.getBoundingClientRect(), after = getComputedStyle(b, "::after");
            return [ Math.round(r.height - parseFloat(after.top) - parseFloat(after.bottom)), Math.round(r.width - parseFloat(after.left) - parseFloat(after.right)) ] });
          return { bar: Math.round(bar.getBoundingClientRect().height), border: style.borderLeftWidth, links: !!document.querySelector("header nav[aria-label] a")?.getClientRects().length,
                   columns: [ ...new Set(columns) ].length, touch: touch } })()
      JS
      assert_equal 56, frame["bar"], section
      assert_equal "0px", frame["border"], "#{section}: no hairlines below lg"
      assert_not frame["links"], "#{section}: the links move to the menu"
      assert_equal 2, frame["columns"], "#{section}: footer in two columns"
      assert_equal 2, frame["touch"].size
      frame["touch"].each { |height, width| assert_operator [ height, width ].min, :>=, 44, "#{section}: touch target #{frame["touch"]}" }
      assert_no_sideways_scroll
    end
  end

  test "public API guide at 375 px: On this page, the authentication strip, an icon Copy and wrapped code" do
    on_host "conectar.localhost"
    page.current_window.resize_to(375, 812)

    %w[token authentication errors records-list records-create records-delete].each do |section|
      visit "/docs/#{section}"
      assert_selector "select", visible: true
      assert_no_selector "nav[aria-label='Guide sections']", visible: true
      assert_no_sideways_scroll
    end

    assert_equal 16, evaluate_script("Math.round(document.querySelector('main select').getBoundingClientRect().left)"), "16 px side margin"
    assert_equal 44, evaluate_script("Math.round(document.querySelector('main select').getBoundingClientRect().height)")

    visit "/docs/authentication"
    header, strip = evaluate_script(<<~JS)
      (() => { const tablist = document.querySelector('#request [role=tablist][aria-label=Authentication]');
               const header = tablist.closest('.border-b').getBoundingClientRect();
               return [header.top, tablist.getBoundingClientRect().top] })()
    JS
    assert_operator strip, :>, header + 40, "Bearer / Basic sits in its own row under the header"
    assert_equal "pre-wrap", evaluate_script("getComputedStyle(document.querySelector('#request pre code span')).whiteSpace")

    visit "/docs/records-create"
    row = evaluate_script(<<~JS)
      (() => { const r = (e) => e.getBoundingClientRect(), panel = document.querySelector("#request");
               const copy = r(panel.querySelector("button[data-action='clipboard#copy']"));
               const auth = r(panel.querySelector("[role=tablist][aria-label=Authentication]")), lang = r(panel.querySelector("[role=tablist][aria-label=Language]"));
               return { copy_left: copy.left, copy_right: copy.right, auth_right: auth.right, lang_right: lang.right,
                        header: r(panel.querySelector("[class*=border-b]")).height } })()
    JS
    assert_in_delta row["copy_right"], row["auth_right"], 1, "Bearer / Basic ends on Copy's right edge"
    assert_in_delta 8, row["copy_left"] - row["lang_right"], 1, "the language ends 8 px before Copy"
    assert_in_delta 44 + 48, row["header"], 1, "Request at 375: a 44 px row and the strip"

    record_clipboard_noop
    %w[idle done].each do |state|
      if state == "done"
        %w[request response].each { |id| find("##{id} button[data-action='clipboard#copy']").click }
        assert_selector "#response [data-clipboard-target=done]:not(.hidden)", visible: :all
      end
      %w[request response].each do |id|
        box = copy_icon_offset(id)
        assert_equal [ 32, 32 ], box["size"].map(&:round), "#{id} Copy is 32 × 32 (#{state})"
        assert_operator box["touch"], :>=, 44, "#{id} Copy has a 44 px touch target"
        assert_in_delta 0, box["dx"], 0.5, "#{id} Copy icon centred horizontally (#{state})"
        assert_in_delta 0, box["dy"], 0.5, "#{id} Copy icon centred vertically (#{state})"
      end
    end
  end

  test "public API guide at 375 px: no Response header hides a tab, in en and pt-BR; long ones show a select" do
    on_host "conectar.localhost"
    page.current_window.resize_to(375, 812)
    selects = %w[authentication errors records-list records-show records-create records-update records-delete]

    { "en" => "en-US,en", "pt-BR" => "pt-BR,pt" }.each do |locale, accept|
      accept_language(accept)
      Api::Guide::SECTIONS.each do |section|
        visit "/docs/#{section}"
        assert_selector "#response[aria-label=#{locale == "en" ? "Response" : "Resposta"}]"
        state = evaluate_script(<<~JS)
          (() => { const panel = document.querySelector("#response");
                   const row = panel.querySelector("[role=tablist]").parentElement;
                   const select = panel.querySelector("select");
                   return { tabs: !!row.offsetParent, fits: row.scrollWidth <= row.clientWidth, select: !!(select && select.offsetParent),
                            page: document.documentElement.scrollWidth <= innerWidth } })()
        JS
        where = "#{section} in #{locale}"
        assert state["page"], "no sideways scroll: #{where}"
        assert_equal selects.include?(section), state["select"], "select shown: #{where}"
        assert(state["select"] || (state["tabs"] && state["fits"]), "no hidden tab: #{where}")
      end
    end
  ensure
    accept_language("en-US,en")
  end

  private

  def assert_row_heights(selector)
    heights = evaluate_script("[...document.querySelectorAll(#{selector.to_json})].map(r => Math.round(r.getBoundingClientRect().height))")
    assert heights.any? && heights.all? { |h| h.between?(56, 64) }, "rows of #{selector} are 56 to 64 px tall, got #{heights}"
  end

  def accept_language(value)
    agent = evaluate_script("navigator.userAgent")
    page.driver.browser.execute_cdp("Emulation.setUserAgentOverride", userAgent: agent, acceptLanguage: value)
  end

  def record_clipboard_noop
    execute_script("navigator.clipboard.writeText = () => Promise.resolve()")
  end

  # The Copy button's size, its touch target and the offset between the centres of the visible icon and the button.
  def copy_icon_offset(id)
    evaluate_script(<<~JS, id)
      ((id) => { const button = document.querySelector(`#${id} button[data-action='clipboard#copy']`); if (!button) return null;
        const icon = [...button.querySelectorAll("svg")].find((svg) => svg.getBoundingClientRect().width > 0);
        const b = button.getBoundingClientRect(), i = icon.getBoundingClientRect();
        const touch = parseFloat(getComputedStyle(button, "::after").height) || 0;
        return { size: [b.width, b.height], touch: touch, dx: (i.left + i.width / 2) - (b.left + b.width / 2), dy: (i.top + i.height / 2) - (b.top + b.height / 2) } })(arguments[0])
    JS
  end

  def on_host(host)
    Capybara.app_host = "http://#{host}"
    self.default_url_options = { host: }
  end

  # The page's title block (`data-page-head`: PageHeader, SettingsLayout, the environment's identity)
  # starts 16 px from the left edge (the shell's gutter, nothing added) and 24 px under the top bar,
  # keeps 24 px above what follows it, and nothing scrolls sideways.
  def assert_gutter(path, gap: 24)
    visit path
    assert_selector "main [data-page-head] h1"
    box = evaluate_script(<<~JS)
      (() => { const head = document.querySelector("main [data-page-head]"), h1 = head.querySelector("h1");
        const shown = e => e.offsetParent && e.getBoundingClientRect().height > 0;
        const left = Math.min(...[...head.children].filter(shown).map(c => c.getBoundingClientRect().left));
        const bottom = Math.max(...[...head.querySelectorAll("h1, p, span")].filter(shown).map(e => e.getBoundingClientRect().bottom));
        let el = head, next = null;
        while (el && !next) { let s = el.nextElementSibling; while (s && !shown(s)) s = s.nextElementSibling; next = s; el = el.parentElement; }
        const bar = document.querySelector("header[class*=shell-top]").getBoundingClientRect().bottom;
        return { left: Math.round(left), gap: Math.round(next.getBoundingClientRect().top - bottom), top: Math.round(h1.getBoundingClientRect().top - bar) }; })()
    JS
    assert_equal 16, box["left"], "the title of #{path} starts 16 px from the edge"
    assert_equal gap, box["gap"], "#{gap} px between the title (and its lines) and what follows it on #{path}"
    assert_equal 24, box["top"], "the title of #{path} starts 24 px under the top bar"
    assert_no_sideways_scroll
  end

  # The last button ends at the row's right edge (within 24 px) and no button starts at its left edge.
  def assert_actions_on_the_right(row_selector, last_label)
    assert_selector row_selector, text: last_label
    assert_no_sideways_scroll
    box = evaluate_script(<<~JS, row_selector)
      (() => { const row = document.querySelector(arguments[0]);
        const buttons = [...row.querySelectorAll("a, button, input[type=submit]")].filter(b => b.offsetParent && b.getBoundingClientRect().width > 0);
        const rect = row.getBoundingClientRect(), last = buttons[buttons.length - 1].getBoundingClientRect();
        const padding = parseFloat(getComputedStyle(row).paddingRight) || 0;
        return { gap: rect.right - padding - last.right, left: Math.min(...buttons.map(b => b.getBoundingClientRect().left)) - rect.left,
                 label: buttons[buttons.length - 1].innerText.trim() }; })()
    JS
    assert_equal last_label, box["label"], "#{last_label} comes last"
    assert_operator box["gap"], :<=, 24, "#{last_label} ends on the right of #{row_selector}"
    assert_operator box["left"], :>, 24, "no action starts on the left of #{row_selector}"
  end

  # The list's column and the side panel: widths, the panel's edges and how far in its title block starts.
  def panel_box
    evaluate_script(<<~JS)
      (() => { const frame = document.querySelector("turbo-frame#record_panel"), panel = frame.querySelector("[data-record-panel-target=panel]");
        const list = frame.parentElement.previousElementSibling, title = panel.querySelector("h2"), head = title.closest(".items-start") || title;
        const f = frame.getBoundingClientRect(), l = list.getBoundingClientRect();
        return { frame: Math.round(f.width), right: Math.round(window.innerWidth - f.right), left: Math.round(f.left), list: Math.round(l.width),
                 list_right: Math.round(l.right), title: Math.round(head.getBoundingClientRect().left - panel.getBoundingClientRect().left) }; })()
    JS
  end

  # Taps the row's second line, away from the name's link: the whole row opens the sheet. What is under
  # the point gets the click from the page, since a native click can get lost under load (see PR 353).
  def tap_row(row)
    page.execute_script("const r = arguments[0].getBoundingClientRect(); document.elementFromPoint(r.left + r.width / 2, r.bottom - 6).click()", row)
  end

  def list_width = evaluate_script("Math.round(document.querySelector('turbo-frame#record_panel').parentElement.previousElementSibling.getBoundingClientRect().width)")

  def assert_no_sideways_scroll
    assert evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the page scrolls sideways"
  end
end
