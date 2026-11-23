require "application_system_test_case"

class TenantShellTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @project = Tenancy::Record.with_tenant("acme") { Organizations::Project.order(:id).first }
    @shop = Tenancy::Record.with_tenant("acme") { Organizations::Project.create!(name: "Shop") }
  end

  teardown do
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    page.current_window.resize_to(1400, 1400)
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    destroy_tenant "acme"
    Platform::Organization.delete_all
  end

  test "F2 gate: every sidebar destination is reachable with the keyboard alone, inside the shell" do
    Tenancy::Record.with_tenant("acme") do
      model = @project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
    end
    sign_in_tenant
    visit tenant_root_path
    assert_current_path tenant_root_path
    assert_selector "#tenant-home h1"
    assert_selector "aside#app-shell-sidebar"
    keys = all("aside nav a[data-nav-key]").map { |link| link["data-nav-key"] }
    model_key = keys.find { |key| key.start_with?("model_") }
    assert model_key, "the published model is missing from the sidebar"
    assert_equal [ "home", "projects", model_key, "models", "access", "activity", "settings" ], keys
    assert_equal %w[ TABLES TEAM CONFIGURATION ], all("aside nav p").map { |kicker| kicker.text.upcase }
    # An area item leads to its first screen, which the trail names.
    trails = { "access" => "People and access", "activity" => "Audit" }

    keys.each do |key|
      press_key :tab
      assert_selector ":focus", text: "Skip to content"
      assert_equal [ "12px", "8px" ], page.evaluate_script("(s => [ s.paddingLeft, s.paddingTop ])(getComputedStyle(document.activeElement))")
      tab_to("a[data-nav-key='#{key}']")
      assert_focus_visible
      assert_ring_inside "aside#app-shell-sidebar nav"
      label = focused["aria-label"]
      # Home is already current on the first lap: wait for the new body, not for aria-current.
      page.execute_script("document.body.dataset.stale = ''")
      press_key :enter
      assert_no_selector "body[data-stale]", visible: :all
      # Turbo may show a cached preview first; a Tab pressed on it is lost when the page swaps in.
      assert_no_selector "html[data-turbo-preview]", visible: :all
      assert_selector "aside#app-shell-sidebar a[data-nav-key='#{key}'][aria-current=page]"
      assert_selector "main", count: 1
      assert_selector "main#main"
      assert_selector "header nav[aria-label=Breadcrumb] [aria-current=page]", text: trails.fetch(key, label)
    end

    # The screens without an item of their own are a ⌘ K away, with their area as hint.
    shortcut "k", ctrlKey: true
    assert_selector "dialog[open] input[role=combobox]:focus"
    assert_selector "dialog[open] a[role=option]", text: /Groups\s*People and access/
    press_key "Groups"
    assert_selector "dialog[open] a[role=option][aria-selected=true]", text: "Groups"
    press_key :enter
    assert_current_path tenant_groups_path
    assert_selector "aside#app-shell-sidebar a[data-nav-key=access][aria-current=page]"
    assert_selector "header nav[aria-label=Breadcrumb] [aria-current=page]", text: "Groups"

    tab_to("aside button[aria-haspopup=menu][aria-label*=Owner]")
    assert_focus_visible
    press_key :down
    assert_selector "[role=menu][aria-label=Account] [role=menuitem]:focus", text: "Account"
    press_key :enter
    assert_current_path tenant_account_path
    assert_selector "aside#app-shell-sidebar"
    assert_selector "main#main"

    tab_to("aside button[aria-haspopup=menu][aria-label*=Owner]")
    press_key :down
    assert_selector "[role=menu][aria-label=Account] [role=menuitem]:focus", text: "Account"
    press_key :down
    assert_selector "[role=menu][aria-label=Account] [role=menuitem]:focus", text: "Log out"
    press_key :enter
    assert_current_path tenant_login_path
  end

  test "keyboard only: skip link, switch project, collapse to the rail and open a menu" do
    sign_in_tenant
    visit tenant_project_path(@project)
    assert_selector "aside#app-shell-sidebar[data-collapsed=false]"

    press_key :tab
    assert_selector ":focus", text: "Skip to content"

    shortcut "ArrowDown", on: find("aside button[aria-haspopup=menu]", text: "Acme")
    assert_selector "[role=menu][aria-label=Project] a:focus", text: "Acme"
    press_key :down
    press_key :enter
    assert_current_path tenant_project_path(@shop)
    assert_selector "aside button[aria-haspopup=menu]", text: "Shop"

    page.execute_script("arguments[0].focus(); arguments[0].click()", find("aside button[aria-label='Collapse sidebar']"))
    assert_selector "aside[data-collapsed=true]"
    assert_selector "aside button[aria-expanded=false][aria-label='Expand sidebar']"
    # The rail hides their text; the browser still names the buttons.
    assert_equal [ "Shop", "One User, Owner" ], all("aside button[aria-haspopup=menu]").map { |button| button.native.accessible_name }
    assert_equal "1", page.driver.browser.manage.cookie_named("chrome_collapsed")[:value]
    visit tenant_project_path(@shop)
    assert_selector "aside[data-collapsed=true]"

    page.execute_script("arguments[0].focus(); arguments[0].click()", find("aside a[data-nav-key=access]"))
    assert_current_path tenant_users_path
    assert_selector "aside a[data-nav-key=access][aria-current=page]"
    assert_includes URI.decode_www_form_component(page.driver.browser.manage.cookie_named("recent_nav")[:value]), "access"

    page.execute_script("arguments[0].focus(); arguments[0].click()", find("aside button[aria-label='Expand sidebar']"))
    assert_selector "aside[data-collapsed=false]"
    assert_selector "aside nav", text: "People and access"
  end

  test "Home and the lockup lead to the environment's home, where a record opened is there to continue" do
    record = Tenancy::Record.with_tenant("acme") do
      model = @project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      Organizations::Model::Entry.for(model).create!(title: "Quarterly plan")
    end
    sign_in_tenant
    visit tenant_project_path(@project)
    assert_no_selector "aside a[aria-current=page]"

    click_js("aside nav a[data-nav-key=home]")
    assert_current_path tenant_root_path
    assert_selector "#tenant-home h1"
    assert_selector "aside a[data-nav-key=home][aria-current=page]"

    visit tenant_record_path(@project, "notes", record.id)
    assert_selector "main h1", text: "Quarterly plan"
    click_js("aside a[href='#{tenant_root_path}']", match: :first)
    assert_current_path tenant_root_path
    within("#home-continue") do
      assert_link "Quarterly plan", href: tenant_record_path(@project, "notes", record.id)
    end
  end

  test "collapsing keeps the icons where they are and the menus as wide as their buttons" do
    sign_in_tenant
    visit tenant_project_path(@project)

    # Sampled in the browser on every frame of the 220 ms collapse.
    xs = page.evaluate_script(<<~JS.gsub("\n", " "))
      new Promise((resolve) => {
        const x = (selector) => Math.round(document.querySelector(selector).getBoundingClientRect().x);
        const rows = [];
        const start = performance.now();
        document.querySelector("aside button[data-action='app-shell#toggle']").click();
        const tick = () => {
          rows.push([ x("a[data-nav-key=access] svg"), x("aside button[aria-haspopup=menu] [role=img]") ]);
          performance.now() - start < 400 ? requestAnimationFrame(tick) : resolve(rows);
        };
        tick();
      })
    JS

    # How many frames fit in 400 ms depends on the machine; two already show a move.
    assert_operator xs.length, :>=, 2
    assert_equal 1, xs.map(&:first).uniq.length, "the nav icon moved while collapsing"
    assert_equal 1, xs.map(&:last).uniq.length, "the project avatar moved while collapsing"

    page.execute_script("arguments[0].focus(); arguments[0].click()", find("aside button[aria-label='Expand sidebar']"))
    assert_selector "aside[data-collapsed=false]"
    wait_for_sidebar_width 240
    widths = ->(button, menu) { page.evaluate_script("[ document.querySelector(\"#{button}\").getBoundingClientRect().width, document.querySelector(\"#{menu}\").getBoundingClientRect().width ].map(Math.round)") }
    shortcut "ArrowDown", on: find("aside button[aria-haspopup=menu]", match: :first)
    assert_selector "[role=menu][aria-label=Project] a:focus"
    button, menu = widths.("aside button[aria-haspopup=menu]", "[role=menu][aria-label=Project]")
    assert_equal button, menu
    shortcut "Escape"
    shortcut "ArrowUp", on: all("aside button[aria-haspopup=menu]").last
    assert_selector "[role=menu][aria-label=Account] [role=menuitem]:focus"
    assert_equal button, widths.("aside button[aria-haspopup=menu]", "[role=menu][aria-label=Account]").last
  end

  test "on a narrow screen the navigation is a drawer that gives the focus back" do
    sign_in_tenant
    page.current_window.resize_to(375, 800)
    visit tenant_project_path(@project)
    assert_no_selector "aside#app-shell-sidebar", visible: :visible
    assert_eventually("the page scrolls sideways") { page.evaluate_script("document.documentElement.scrollWidth <= window.innerWidth") }

    page.execute_script("arguments[0].focus(); arguments[0].click()", find("header button[aria-label='Open navigation'][aria-expanded=false]"))
    assert_selector "dialog[open] nav a[data-nav-key=access]"
    assert_selector "header button[aria-label='Open navigation'][aria-expanded=true]"
    press_key :escape
    assert_no_selector "dialog[open]"
    assert_equal "Open navigation", focused["aria-label"]
    assert_selector "header button[aria-label='Open navigation'][aria-expanded=false]"

    page.execute_script("arguments[0].focus(); arguments[0].click()", find("header button[aria-label='Open navigation']"))
    page.execute_script(<<~JS)
      const drawer = document.querySelector("header dialog[data-drawer]");
      window.drawerNavigation = [];
      drawer.addEventListener("transitionend", (event) => {
        if (event.propertyName === "translate" && !drawer.open) window.drawerNavigation.push("closed");
      });
      document.addEventListener("turbo:render", () => window.drawerNavigation.push("rendered"), { once: true });
    JS
    click_js "dialog[open] nav a[data-nav-key=access]"
    assert_current_path tenant_users_path
    assert_no_selector "dialog[open]"
    assert_eventually("the drawer did not finish closing before rendering") do
      page.evaluate_script("window.drawerNavigation") == [ "closed", "rendered" ]
    end
  end

  test "people: the sheet opens beside the list and a person is added through the dialog" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Ada", last_name: "Lovelace", email: "ada-sheet@example.com", password: "password")
    end
    sign_in_tenant
    visit tenant_users_path(q: "ada")

    loading_panel { click_js("tr[data-record-id] a", text: "Ada Lovelace") }
    assert_selector "turbo-frame#record_panel h2", text: "Ada Lovelace"
    assert_selector "tr[aria-current=true]", text: "Ada Lovelace"
    assert_current_path(/record=\d+/)
    assert_field "q", with: "ada"
    press "Close panel"
    assert_no_selector "turbo-frame#record_panel h2"
    assert_current_path tenant_users_path(q: "ada")

    visit tenant_users_path
    activate "Add person"
    within "dialog[open]" do
      assert_selector "h2", text: "Add person to Acme"
      assert_no_field "organizations_user[password]"
      toggle_labeled "Set a password now"
      fill_labeled "organizations_user[first_name]", with: "Grace"
      fill_labeled "organizations_user[last_name]", with: "Hopper"
      fill_labeled "organizations_user[email]", with: "grace@example.com"
      fill_labeled "organizations_user[password]", with: "password"
      fill_labeled "organizations_user[password_confirmation]", with: "password"
      assert_selector "turbo-frame#access_preview [data-access-summary]", text: "via Members"
    end
    submit_open_dialog "Add person"
    assert_selector "turbo-frame#record_panel h2", text: "Grace Hopper"
    assert_selector "#toasts [data-flash=notice][role=status]", text: "Created"
    # On a wide screen the toast sits at the bottom right of the page, clear of the top bar and beside
    # the open panel, whose actions it does not cover.
    toast = box_of("#toasts [data-flash=notice]")
    assert_in_delta 16, box_of("turbo-frame#record_panel")["left"] - toast["right"], 1
    assert_in_delta 16, page.evaluate_script("innerHeight") - toast["bottom"], 1
    assert_operator toast["width"], :<=, 360
    assert_selector "tr[aria-current=true]", text: "Grace Hopper"

    # Ctrl+Enter saves and opens the dialog again, as the record panel does, also the second time.
    visit tenant_users_path
    activate "Add person"
    [ %w[Linus Torvalds], %w[Ken Thompson] ].each do |first, last|
      within "dialog[open]" do
        toggle_labeled "Set a password now" unless page.has_field?("organizations_user[password]", visible: true)
        fill_labeled "organizations_user[first_name]", with: first
        fill_labeled "organizations_user[last_name]", with: last
        fill_labeled "organizations_user[email]", with: "#{first.downcase}@example.com"
        fill_labeled "organizations_user[password]", with: "password"
        fill_labeled "organizations_user[password_confirmation]", with: "password"
        page.execute_script("document.querySelector('#new-person-form').dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', ctrlKey: true, bubbles: true }))")
      end
      assert_selector "tr[data-record-id]", text: "#{first} #{last}"
      assert_selector "dialog[open] h2", text: "Add person to Acme"
    end
    press_key :escape

    # The row menu edits in the dialog, beside the list.
    visit tenant_users_path(q: "grace")
    page.execute_script("arguments[0].click()", find("tr[data-record-id]", text: "Grace Hopper").find("button[aria-label='Actions for Grace Hopper']"))
    page.execute_script("arguments[0].click()", find("a[role=menuitem]", text: "Edit", visible: :all))
    assert_selector "turbo-frame#record_panel dialog[open] h2", text: "Edit name"

    # A phone keeps the page inside its width: each row reads in two lines, the secondary columns fold
    # away, and what is still too wide (a long e-mail) is cut in its line, so neither the page nor the list scrolls.
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Maria Eduarda", last_name: "Albuquerque de Vasconcelos Pimentel", password: "password", password_confirmation: "password",
        email: "maria.eduarda.albuquerque.vasconcelos.pimentel@empresa-com-nome-bem-comprido.com.br")
    end
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 800, deviceScaleFactor: 1, mobile: true)
    visit tenant_users_path
    assert_selector "tr[data-record-id]", minimum: 3
    assert_eventually("the page scrolls sideways") { page.evaluate_script("document.documentElement.scrollWidth") == 390 }
    assert_eventually("the list scrolls sideways inside its card") { page.evaluate_script("(function(){ var card = document.querySelector('table').parentElement; return card.scrollWidth <= card.clientWidth })()") }
  end

  test "a collapsed sidebar stays collapsed through cached previews and the Back button" do
    sign_in_tenant
    visit tenant_project_path(@project)
    # Every render, the preview from Turbo's cache included, leaves its state here.
    page.execute_script(<<~JS)
      window.sidebarStates = [];
      document.addEventListener("turbo:render", () => window.sidebarStates.push(document.getElementById("app-shell-sidebar").dataset.collapsed));
    JS

    # People is cached with the sidebar open; it is collapsed on Settings and People is visited again.
    click_js("aside a[data-nav-key=access]")
    assert_current_path tenant_users_path
    click_js("aside a[data-nav-key=settings]")
    assert_selector "aside a[data-nav-key=settings][aria-current=page]"
    click_js("aside button[aria-label='Collapse sidebar']")
    assert_selector "aside[data-collapsed=true]"
    page.execute_script("window.sidebarStates = []")
    click_js("aside a[data-nav-key=access]")
    assert_selector "aside a[data-nav-key=access][aria-current=page]"
    assert_no_selector "html[data-turbo-preview]", visible: :all
    assert_equal [ "true" ], page.evaluate_script("window.sidebarStates").uniq
    assert_selector "aside button[aria-expanded=false][aria-label='Expand sidebar']"

    # Back restores Settings from the cache, taken with the sidebar collapsed; it was expanded since.
    click_js("aside button[aria-label='Expand sidebar']")
    assert_selector "aside[data-collapsed=false]"
    page.execute_script("window.sidebarStates = []")
    page.go_back
    assert_selector "aside a[data-nav-key=settings][aria-current=page]"
    assert_equal [ "false" ], page.evaluate_script("window.sidebarStates").uniq
    assert_selector "aside button[aria-expanded=true][aria-label='Collapse sidebar']"
  end

  test "each visit tells the page transition how the screens relate, with each transition name once" do
    model, field, record = Tenancy::Record.with_tenant("acme") do
      model = @project.models.create!(name: "Note", identifier: "notes")
      field = model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
      model.apply_publication!
      [ model, field, Organizations::Model::Entry.for(model).create!(title: "First") ]
    end
    sign_in_tenant
    visit tenant_records_path(@project, "notes")
    assert_unique_transition_names
    # Counts the transitions that run, and any the browser drops (a name used twice, say).
    page.execute_script(<<~JS)
      window.transitions = { ran: [], dropped: [] };
      const start = document.startViewTransition.bind(document);
      document.startViewTransition = (update) => {
        const transition = start(update);
        transition.ready.then(() => window.transitions.ran.push(document.documentElement.dataset.nav), (error) => window.transitions.dropped.push(error.message));
        return transition;
      };
    JS

    loading_panel { click_js("tbody a[href*='record=#{record.id}']") }
    assert_selector "#record_panel h2", text: "First"
    within("#record_panel") { activate_nav "Open" }
    assert_current_path tenant_record_path(@project, "notes", record.id)
    assert_navigation "deeper"

    # The crumb goes back to the list with the record still open beside it.
    click_js("#shell-trail a", text: "Note")
    assert_current_path tenant_records_path(@project, "notes", record: record.id)
    assert_navigation "up"

    click_js("header a", text: "Structure")
    assert_selector "header [aria-current]", text: "Structure"
    assert_navigation "same"
    # The builder's canvas and panels move on their own (from the tables they slide in at the sides).
    assert_equal [ "part-builder-pending part", "part-builder-fields part start", "part-schema-canvas part frame", "part-canvas-organize part frame",
                   "part-canvas-new-table part frame", "part-builder-inspector part end" ],
      page.evaluate_script("Array.from(document.querySelectorAll('[data-transition-part]'), (part) => `${part.style.viewTransitionName} ${part.style.viewTransitionClass}`)")

    # A field picked in the builder (or the answer to its forms) is the same screen: it changes in place.
    page.execute_script("Turbo.visit(arguments[0])", tenant_model_path(@project, model, field: field.id))
    assert_current_path tenant_model_path(@project, model, field: field.id)
    assert_navigation "none"

    click_js("aside a[data-nav-key=access]")
    assert_current_path tenant_users_path
    assert_navigation "sibling"

    # Another tab of the area: its title and tabs stay put, only the list under them moves.
    click_js("nav[data-transition-keep=access-tabs] a", text: "Roles")
    assert_selector "nav[data-transition-keep=access-tabs] [aria-current=page]", text: "Roles"
    assert_navigation "sibling"
    assert_equal %w[keep-access-header keep-access-tabs], page.evaluate_script(<<~JS.gsub("\n", " "))
      Array.from(document.querySelectorAll("[data-transition-keep]"), (element) => element.style.viewTransitionName)
    JS

    page.go_back
    assert_current_path tenant_users_path
    assert_navigation "none"
    assert_eventually("the transitions did not all run") { page.evaluate_script("window.transitions.ran.length") == 5 }
    assert_equal({ "ran" => %w[deeper up same sibling sibling], "dropped" => [] }, page.evaluate_script("window.transitions"))
  end

  private
    def assert_navigation(kind)
      assert_selector "html[data-nav=#{kind}]", visible: :all
      assert_unique_transition_names
    end

    # A name used twice makes the browser drop the whole transition, with no error on the page.
    def assert_unique_transition_names
      names = page.evaluate_script(<<~JS.gsub("\n", " "))
        Array.from(document.querySelectorAll("body *"))
          .filter((element) => element.checkVisibility())
          .map((element) => getComputedStyle(element).viewTransitionName)
          .filter((name) => name !== "none")
      JS
      assert_includes names, "shell-page"
      assert_equal names.uniq, names, "a view-transition-name repeats"
    end

    # Keys to the focused element by JS (a visit just before can leave the window without focus).
    # What the browser does with a key the page left alone: Enter activates a link or button, Escape
    # closes a modal dialog. A synthetic keydown never does it on its own.
    def native_default(key, script)
      page.execute_script(<<~JS, key)
        const event = new KeyboardEvent("keydown", { key: arguments[0], bubbles: true, cancelable: true });
        (document.activeElement || document.body).dispatchEvent(event);
        if (!event.defaultPrevented) { #{script} }
      JS
    end

    # Tab moves the focus, which only a native key does.
    def press_key(key)
      case key
      when :tab then native_keys :tab
      when String then type_js page.evaluate_script("document.activeElement"), key
      when :enter then native_default("Enter", "document.activeElement.matches('a, button') && document.activeElement.click()")
      when :escape then native_default("Escape", "document.querySelector('dialog[open]')?.requestClose()")
      else shortcut({ down: "ArrowDown", up: "ArrowUp" }.fetch(key))
      end
    end

    # The width animates for 220 ms after `data-collapsed` flips.
    def wait_for_sidebar_width(width)
      assert_eventually("sidebar is not #{width}px wide") { page.evaluate_script("Math.round(document.querySelector('aside').getBoundingClientRect().width)") == width }
    end

    def focused
      page.driver.browser.switch_to.active_element
    end

    def tab_to(selector, limit: 60)
      limit.times do
        return if page.evaluate_script("document.activeElement.matches(#{selector.to_json})")
        press_key :tab
      end
      flunk "Tab never reached #{selector}"
    end

    # The ring is 2 px wide and 2 px away: 4 px on each side must fit inside the clipping box.
    def assert_ring_inside(box)
      edges = page.evaluate_script(<<~JS.gsub("\n", " "))
        (() => {
          const ring = document.activeElement.getBoundingClientRect();
          const clip = document.querySelector(#{box.to_json}).getBoundingClientRect();
          return [ ring.left - 4 >= clip.left, ring.right + 4 <= clip.right, ring.top - 4 >= clip.top, ring.bottom + 4 <= clip.bottom ];
        })()
      JS
      assert_equal [ true, true, true, true ], edges, "the focus ring is cut by #{box}"
    end

    def assert_focus_visible
      style = page.evaluate_script("(e => [ e.matches(':focus-visible'), getComputedStyle(e).outlineStyle ])(document.activeElement)")
      assert_equal [ true, "solid" ], style, "the focused element shows no focus ring"
    end
end
