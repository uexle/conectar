require "application_system_test_case"

class TenantCommandPaletteTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @project, @record = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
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

  test "keyboard: open with Ctrl+K, go to a table, find a record and run an action of the page" do
    sign_in_tenant
    visit tenant_project_path(@project)

    shortcut
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_equal "combobox", focused[:role]

    type "not"
    assert_selector "[role=option][aria-selected=true]", text: "Note"
    key "Enter"
    assert_current_path tenant_records_path(@project, "notes")
    assert_no_selector "dialog[aria-label='Command palette'][open]"

    shortcut
    type "alph"
    assert_selector "[role=option]", text: /\AAlpha\s+Note\z/
    assert_selector "[role=option][aria-selected=true]", text: /\AAlpha\s+Note\z/
    key "Enter"
    assert_current_path tenant_record_path(@project, "notes", @record.id)

    visit tenant_records_path(@project, "notes")
    shortcut
    type "new"
    assert_selector "[role=group] [role=option]", text: "New"
    key "Enter"
    assert_current_path tenant_records_path(@project, "notes", record: "new")
    assert_selector "#record_panel h2", text: "New record"
  end

  test "the arrows move through the rows and the palette gives the focus back when it closes" do
    sign_in_tenant
    visit tenant_project_path(@project)

    page.execute_script("arguments[0].focus(); arguments[0].click()", find(:link_or_button, "Search or go to…"))
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_selector "[role=option][aria-selected=true]", text: "Home"
    key "ArrowDown"
    assert_selector "[role=option][aria-selected=true]", text: "Projects"
    key "ArrowUp"
    key "ArrowUp"
    # Up from the first row wraps to the last: the home's last action (New table, API reference, then the copy).
    assert_selector "[role=option][aria-selected=true]", text: "Copy the API address"

    type "zzzz"
    assert_selector "dialog[open] p", text: "Nothing found"

    page.execute_script("document.querySelector('dialog[open]').close()")
    assert_no_selector "dialog[aria-label='Command palette'][open]"
    assert_equal "Search or go to…", focused[:"aria-label"]

    shortcut
    assert_selector "dialog[aria-label='Command palette'][open]"
    shortcut
    assert_no_selector "dialog[aria-label='Command palette'][open]"
  end

  test "a member does not find the tables or the records the permissions do not reach" do
    Tenancy::Record.with_tenant("acme") do
      Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password")
    end
    sign_in_tenant("member@example.com")
    visit tenant_root_path

    shortcut
    assert_selector "dialog[aria-label='Command palette'][open] [role=option]", text: "Account"
    assert_no_selector "dialog[open] [role=option]", text: "Users"
    type "note"
    assert_selector "dialog[open] p", text: "Nothing found"
    type "alpha"
    assert_selector "dialog[open] p", text: "Nothing found"
    assert_no_selector "dialog[open] [role=option]"
  end

  test "on a narrow screen the drawer opens it and going somewhere closes everything" do
    sign_in_tenant
    page.current_window.resize_to(375, 800)
    visit tenant_project_path(@project)

    click_in_page "button[aria-label='Open navigation']"
    assert_selector "dialog[open]"
    click_in_page "dialog[open] button[aria-label='Search or go to…']"
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_operator page.evaluate_script("document.documentElement.scrollWidth"), :<=, 375

    type "note"
    key "Enter"
    assert_current_path tenant_records_path(@project, "notes")
    assert_no_selector "dialog[open]"
  end

  test "an action of the page runs, with its icon and shortcut, and what cannot be clicked is not offered" do
    sign_in_tenant
    visit tenant_project_path(@project)
    page.execute_script(<<~JS)
      const main = document.querySelector("#main");
      const add = (label, attributes = {}, wrapper = null) => {
        const button = document.createElement("button");
        button.type = "button";
        button.dataset.command = label;
        Object.assign(button, attributes);
        (wrapper || main).append(button);
        return button;
      };
      const visible = add("Visible action");
      visible.dataset.commandShortcut = "V";
      visible.dataset.commandIcon = '<svg id="custom-icon" viewBox="0 0 8 8"><circle cx="4" cy="4" r="3"></circle></svg>';
      visible.addEventListener("click", () => { window.ran = true });
      add("Disabled action", { disabled: true });
      add("Hidden action", {}, main.appendChild(Object.assign(document.createElement("div"), { hidden: true })));
      add("Inert action", {}, main.appendChild(Object.assign(document.createElement("div"), { inert: true })));
      add("Aria disabled action").setAttribute("aria-disabled", "true");
    JS

    shortcut
    assert_selector "[role=option]", text: "Visible action"
    assert_selector "[role=option] span svg#custom-icon"
    assert_selector "[role=option] kbd", text: "V"
    %w[ Disabled Hidden Inert ].each { |name| assert_no_selector "[role=option]", text: "#{name} action" }
    assert_no_selector "[role=option]", text: "Aria disabled action"

    type "visible"
    key "Enter"
    assert_no_selector "dialog[aria-label='Command palette'][open]"
    assert_eventually("the action was not clicked") { page.evaluate_script("window.ran") }
  end

  test "an action inside a dialog of the page leaves that dialog open" do
    sign_in_tenant
    visit tenant_project_path(@project)
    page.execute_script(<<~JS)
      const dialog = document.createElement("dialog");
      dialog.id = "page-dialog";
      dialog.innerHTML = '<button type="button" data-command="Inner action">Inner</button>';
      document.querySelector("#main").append(dialog);
      dialog.showModal();
    JS

    shortcut
    type "inner"
    key "Enter"

    assert_no_selector "dialog[aria-label='Command palette'][open]"
    assert_selector "dialog#page-dialog[open]"
  end

  test "G and a letter go where the sidebar goes, and / opens the palette" do
    sign_in_tenant
    visit tenant_project_path(@project)

    { "s" => tenant_models_path(@project), "u" => tenant_users_path, "a" => tenant_audit_events_path, "c" => tenant_settings_path,
      "m" => tenant_account_path, "p" => tenant_projects_path, "h" => tenant_root_path }.each do |letter, path|
      key "g"
      key letter
      assert_current_path path
    end

    key "g"
    key "z"
    assert_current_path tenant_root_path, ignore_query: false

    key "/"
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_equal "combobox", focused[:role]
  end

  # Native keys, not dispatched events: what a person types goes through the browser's own path.
  test "G and a letter typed on the keyboard arm the sidebar and go; with the preference Off they do nothing and Ctrl+K still opens the palette" do
    sign_in_tenant
    visit tenant_project_path(@project)

    native_keys "g"
    assert_selector "[data-controller~=keyboard][data-go-armed=sidebar]"
    native_keys "p"
    assert_current_path tenant_projects_path

    visit tenant_account_path
    page.execute_script("arguments[0].click()", find("label", text: "Off", exact_text: true))
    assert_eventually("the preference was not saved") { Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email).keyboard_shortcuts == false } }
    assert_no_selector "[data-action~='keydown@window->keyboard#press']"

    visit tenant_project_path(@project)
    native_keys "g"
    assert_no_selector "[data-go-armed]", wait: 0.5
    native_keys "p"
    assert_current_path tenant_project_path(@project)
    native_keys "/"
    assert_no_selector "dialog[aria-label='Command palette'][open]"

    page.driver.browser.action.key_down(:control).send_keys("k").key_up(:control).perform
    assert_selector "dialog[aria-label='Command palette'][open]"
    assert_no_selector "dialog[open] a[role=option] kbd", text: /\AG\z/
  end

  test "C copies the API address of the grid as it shows, from the key and from the palette, and says so in a toast" do
    Tenancy::Record.with_tenant("acme") do
      notes = Organizations::Model::Entry.for(@project.models.find_by!(identifier: "notes"))
      %w[ Gamma Beta ].each { |title| notes.create!(title:) }
    end
    sign_in_tenant
    visit tenant_records_path(@project, "notes")
    record_clipboard

    activate "Title"
    assert_selector "th[aria-sort=ascending]", text: "Title"
    activate "Title"
    assert_selector "th[aria-sort=descending]", text: "Title"
    type_js find("input[name=q]"), "a"
    assert_current_path(/q=a/)
    origin = page.evaluate_script("location.origin")
    address = "#{origin}/api/projects/#{@project.identifier}/notes?dir=desc&q=a&sort=title"
    assert_selector "[data-api-address][data-clipboard-text-value='#{address}']"

    # In the search field C is a letter of the search; out of it, the shortcut.
    key "c"
    assert_no_selector "#toasts [data-flash=notice]", wait: 0.5
    page.execute_script("document.activeElement.blur()")
    key "c"
    assert_selector "#toasts [data-flash=notice]", text: "API address copied"
    assert_equal address, page.evaluate_script("window.copiedText")

    page.execute_script("window.copiedText = null")
    shortcut
    type "copy the api"
    assert_selector "dialog[open] [role=option]", text: /\ACopy the API address\s*C\z/
    key "Enter"
    assert_eventually("the palette did not copy") { page.evaluate_script("window.copiedText") == address }

    page.execute_script("navigator.clipboard.writeText = () => Promise.reject(new DOMException('denied', 'NotAllowedError'))")
    key "c"
    assert_selector "#toasts [data-flash=alert]", text: "Couldn't copy the address"
  end

  # No button on screen: the native C presses the hidden action, at 375 px as on a wide screen, and the toast says so.
  test "the native C copies the API address with no button on screen at 375 px on the grid, the record and the account" do
    sign_in_tenant
    page.current_window.resize_to(375, 812)
    [ tenant_records_path(@project, "notes"), tenant_record_path(@project, "notes", @record.id), tenant_account_path ].each do |path|
      visit path
      record_clipboard
      assert_no_button "Copy the API address"
      # One action in view (the record page has a variant per viewport), its button hidden.
      in_view = page.evaluate_script("[ ...document.querySelectorAll('[data-api-address]') ].filter((element) => element.checkVisibility() && element.querySelector('button[hidden][aria-keyshortcuts=C]')).map((element) => element.dataset.clipboardTextValue)")
      assert_equal 1, in_view.size
      native_keys "c"
      assert_selector "#toasts [data-flash=notice]", text: "API address copied"
      assert_equal in_view.first, page.evaluate_script("window.copiedText")
    end
  end

  test "G armed shows the sidebar's letters and dims the rest, a letter flashes its item and is said aloud" do
    sign_in_tenant
    visit tenant_project_path(@project)
    assert_no_selector "aside#app-shell-sidebar [data-go-hint]"

    key "g"
    assert_selector "[data-controller~=keyboard][data-go-armed=sidebar]"
    assert_equal %w[ H P S U A C M ], page.all("aside#app-shell-sidebar [data-go-hint]").map { |hint| hint["data-go-hint"] }
    assert_selector "aside#app-shell-sidebar a[aria-label=Projects] kbd", text: "P"
    assert_no_selector "[data-keyboard-target=chip]"
    assert_operator page.evaluate_script("+getComputedStyle(document.querySelector('[data-controller~=keyboard] .bg-ui-veil')).opacity"), :>, 0
    assert_no_selector "[data-go-armed]", wait: 3
    assert_no_selector "aside#app-shell-sidebar [data-go-hint]"

    # The click is held back here, so what the keys did is still on the page to look at.
    pressed, armed = page.evaluate_script(<<~JS)
      (() => {
        document.addEventListener("click", (event) => event.preventDefault(), { capture: true, once: true });
        for (const key of [ "g", "p" ]) for (const type of [ "keydown", "keyup" ]) window.dispatchEvent(new KeyboardEvent(type, { key, bubbles: true, cancelable: true }));
        return [ [ ...document.querySelectorAll("[data-key-pressed]") ].map((element) => element.getAttribute("aria-label")),
                 document.querySelector("[data-go-armed]") !== null ];
      })()
    JS
    assert_equal [ "Projects" ], pressed
    assert_not armed
    assert_selector "#keyboard-status[role=status][aria-live=polite].sr-only", text: "Going to Projects", visible: :all
    assert_no_selector "[data-key-pressed]"

    key "g"
    key "z"
    assert_no_selector "[data-go-armed]", wait: 0
    assert_current_path tenant_project_path(@project)
  end

  test "without the sidebar in view, G shows the sequence in a chip; reduced motion keeps the keys and drops the press" do
    sign_in_tenant
    page.current_window.resize_to(375, 812)
    visit tenant_project_path(@project)

    key "g"
    assert_selector "[data-go-armed=chip]"
    assert_selector "[data-keyboard-target=chip][aria-hidden=true]", text: /\AG\s*H\s*Home.*P\s*Projects.*M\s*Account\z/m
    assert_no_selector "aside#app-shell-sidebar [data-go-hint]"
    key "p"
    assert_current_path tenant_projects_path

    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "reduce" } ])
    page.current_window.resize_to(1400, 1000)
    visit tenant_project_path(@project)
    pressed = page.evaluate_script(<<~JS)
      (() => {
        document.addEventListener("click", (event) => event.preventDefault(), { capture: true });
        for (const key of [ "g", "p", "n" ]) window.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true }));
        return document.querySelectorAll("[data-key-pressed]").length;
      })()
    JS
    assert_equal 0, pressed
    assert_selector "#keyboard-status", text: "New table", visible: :all
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
  end

  test "the palette shows the keys: G and a letter in Go to, the action's own key in Actions" do
    sign_in_tenant
    visit tenant_project_path(@project)

    shortcut
    assert_selector "dialog[open] a[role=option]", text: /\AHome\s*G H\z/
    assert_selector "dialog[open] a[role=option]", text: /\AStructure.*G S\z/m
    assert_selector "dialog[open] a[role=option]", text: /\AAccount\s*G M\z/
    assert_no_selector "dialog[open] a[role=option][href='#{tenant_records_path(@project, "notes")}'] kbd"
    type "new table"
    assert_selector "dialog[open] [role=option]", text: /\ANew table\s*N\z/
    type "api reference"
    assert_selector "dialog[open] [role=option]", text: /\AAPI reference\z/
  end

  test "native N in People opens Add person only while single keys are on, and E opens the person's editor" do
    sign_in_tenant
    page.current_window.resize_to(375, 812)
    visit tenant_users_path
    native_keys "n"
    assert_selector "dialog[open] h2", text: "Add person"
    native_keys :escape
    assert_no_selector "dialog[open]"

    owner = Tenancy::Record.with_tenant("acme") { Organizations::User.find_by!(email: platform_users(:one).email) }
    visit tenant_user_path(owner)
    native_keys "e"
    assert_selector "dialog[open] h2", text: "Edit name"

    Tenancy::Record.with_tenant("acme") { owner.update!(keyboard_shortcuts: false) }
    visit tenant_users_path
    assert_no_selector "[aria-keyshortcuts=N]"
    native_keys "n"
    assert_no_selector "dialog[open]"
    native_ctrl "k"
    within(find("[role=option]", text: "Add person")) { assert_no_selector "kbd" }
  end

  test "N presses the screen's New: the one button in view, at each width" do
    sign_in_tenant
    visit tenant_project_path(@project)
    key "n"
    assert_current_path tenant_models_path(@project, new: 1)

    page.current_window.resize_to(375, 812)
    visit tenant_project_path(@project)
    key "n"
    assert_current_path tenant_models_path(@project, new: 1)
  end

  test "N on the environment's home opens a new project, with one project too" do
    sign_in_tenant
    visit tenant_root_path
    key "n"
    assert_current_path tenant_projects_path(new: 1)
  end

  # The pictures of a View Transition sit above the top layer: a page that opens its dialog as it
  # loads must not move, or the page slides over the dialog. Watched frame by frame from the window,
  # which outlives Turbo's visits.
  test "a New that opens its dialog on the next page opens it without the page moving over it" do
    sign_in_tenant
    visit tenant_root_path
    watch_frames
    key "n"
    assert_selector "dialog#new-project-dialog[open]"
    assert_dialog_never_under_a_transition

    visit tenant_project_path(@project)
    watch_frames
    key "n"
    assert_selector "dialog#new-table-dialog[open]"
    assert_dialog_never_under_a_transition

    visit tenant_project_path(@project)
    watch_frames
    click_on "New table"
    assert_selector "dialog#new-table-dialog[open]"
    assert_dialog_never_under_a_transition
  end

  test "a single key is the field's, the open dialog's, the composition's; the browser's keys stay with the browser" do
    sign_in_tenant
    visit tenant_project_path(@project)
    page.execute_script(<<~JS)
      const field = document.createElement("input");
      field.id = "page-field";
      document.querySelector("#main").append(field);
      field.focus();
    JS
    %w[ g h n / ].each { |name| key name }
    assert_current_path tenant_project_path(@project)
    assert_no_selector "dialog[aria-label='Command palette'][open]"

    page.execute_script("document.activeElement.blur()")
    page.execute_script("window.dispatchEvent(new KeyboardEvent('keydown', { key: 'n', isComposing: true, bubbles: true, cancelable: true }))")
    assert_current_path tenant_project_path(@project)

    page.execute_script(<<~JS)
      const dialog = document.createElement("dialog");
      dialog.id = "page-dialog";
      dialog.textContent = "A dialog of the page";
      document.querySelector("#main").append(dialog);
      dialog.showModal();
    JS
    %w[ n / ].each { |name| key name }
    assert_current_path tenant_project_path(@project)
    assert_selector "dialog#page-dialog[open]"
    page.execute_script("document.querySelector('#page-dialog').close()")

    prevented = page.evaluate_script(<<~JS)
      [ ...["l", "t", "w", "r", "f", "p", "d"].flatMap((key) => [ { key, ctrlKey: true }, { key, metaKey: true } ]), { key: "Tab" }, { key: "F6" } ].map((init) => {
        const event = new KeyboardEvent("keydown", { ...init, bubbles: true, cancelable: true });
        window.dispatchEvent(event);
        return event.defaultPrevented;
      })
    JS
    assert_equal [ false ] * 16, prevented
    assert_current_path tenant_project_path(@project)
  end

  test "closing the palette or following a Go to key leaves no outline on the page" do
    sign_in_tenant
    visit tenant_project_path(@project)

    outline = "[ document.activeElement === document.querySelector('main#main'), getComputedStyle(document.querySelector('main#main')).outlineStyle ]"
    page.execute_script("document.querySelector('main#main').focus()")
    shortcut
    assert_selector "dialog[aria-label='Command palette'][open]"
    shortcut
    assert_no_selector "dialog[aria-label='Command palette'][open]"
    focused_main, style = page.evaluate_script(outline)
    assert focused_main
    assert_equal "none", style
  end

  test "Edit on a record shows its button and goes to its form from the native E and from the palette" do
    sign_in_tenant
    visit tenant_record_path(@project, "notes", @record.id)

    assert_selector "main a[data-command=Edit][aria-keyshortcuts=E]", text: "Edit", visible: true
    native_keys "e"
    assert_current_path edit_tenant_record_path(@project, "notes", @record.id)

    visit tenant_record_path(@project, "notes", @record.id)
    page.driver.browser.action.key_down(:control).send_keys("k").key_up(:control).perform
    assert_selector "dialog[aria-label='Command palette'][open]"
    native_keys "edit"
    assert_selector "[role=group] [role=option][aria-selected=true]", text: /\AEdit\s*E\z/
    native_keys :enter
    assert_current_path edit_tenant_record_path(@project, "notes", @record.id)
  end

  # Selenium does not repeat a held key; Chrome's input pipeline (CDP) sends the auto-repeat natively.
  test "G held keeps the sidebar armed until it comes up, then waits a second for the letter; Esc, a modifier and leaving the window end it" do
    sign_in_tenant
    visit tenant_project_path(@project)
    armed = "[data-controller~=keyboard][data-go-armed=sidebar]"
    await_window_focus

    page.driver.browser.action.key_down("g").perform
    assert_selector armed
    3.times { page.driver.browser.execute_cdp("Input.dispatchKeyEvent", type: "keyDown", key: "g", code: "KeyG", text: "g", windowsVirtualKeyCode: 71, autoRepeat: true) }
    sleep 1.5
    assert_selector armed, wait: 0
    page.driver.browser.action.key_up("g").perform
    assert_selector armed, wait: 0
    assert_no_selector armed, wait: 2

    page.driver.browser.action.key_down("g").perform
    sleep 1.2
    native_keys "p"
    assert_current_path tenant_projects_path
    page.driver.browser.action.key_up("g").perform

    page.driver.browser.action.key_down("g").perform
    assert_selector armed
    native_keys :escape
    assert_no_selector armed, wait: 0.5
    page.driver.browser.action.key_up("g").perform

    page.driver.browser.action.key_down("g").perform
    assert_selector armed
    page.driver.browser.action.key_down(:shift).perform
    assert_no_selector armed, wait: 0.5
    page.driver.browser.action.key_up(:shift).key_up("g").perform

    page.driver.browser.action.key_down("g").perform
    assert_selector armed
    page.execute_script("window.dispatchEvent(new Event('blur'))")
    assert_no_selector armed, wait: 0.5
    page.driver.browser.action.key_up("g").perform
    assert_no_selector armed, wait: 0
  end

  test "a reader of the table gets neither New nor Edit, nor the records of the tables it cannot read" do
    Tenancy::Record.with_tenant("acme") do
      role = Organizations::Role.create!(name: "Note reader")
      role.permissions.create!(project: @project.identifier, resource: "notes", action: "read", scope: "own")
      group = Organizations::Group.create!(name: "Note readers")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(first_name: "Mem", last_name: "Ber", email: "reader@example.com", password: "password", skip_default_group: true)
      user.memberships.create!(group:)
    end
    sign_in_tenant("reader@example.com")
    visit tenant_records_path(@project, "notes")

    shortcut
    assert_selector "[role=option]", text: "Note"
    type "new"
    assert_selector "dialog[open] p", text: "Nothing found"
    visit tenant_record_path(@project, "notes", @record.id)
    shortcut
    type "edit"
    assert_selector "dialog[open] p", text: "Nothing found"
  end

  test "the records search says it is loading, says when it failed and never shows an answer that came late" do
    sign_in_tenant
    visit tenant_records_path(@project, "notes")
    page.execute_script(<<~JS)
      const row = (text) => `<a role="option" id="stub-${text}" href="#" tabindex="-1">${text}</a>`
      window.fetch = (url) => new Promise((resolve, reject) => {
        const q = new URL(url).searchParams.get("q")
        if (q === "boom") reject(new TypeError("offline"))
        else if (q === "ab") window.answerLate = () => resolve(new Response(row("OLD")))
        else resolve(new Response(row("NEW")))
      })
    JS

    shortcut
    type "boom"
    assert_selector "dialog[open] p", text: "Couldn't search records"

    type "ab"
    assert_selector "dialog[open] p", text: "Searching records…"
    assert_eventually("the search for ab never left") { page.evaluate_script("typeof window.answerLate === 'function'") }
    type "abc"
    assert_selector "dialog[open] [role=option]", text: "NEW"
    page.execute_script("window.answerLate()")
    frames = "requestAnimationFrame(() => requestAnimationFrame(arguments[0]))"
    evaluate_async_script(frames)
    assert_no_selector "dialog[open] [role=option]", text: "OLD"
    assert_selector "dialog[open] [role=option]", text: "NEW"
  end

  private

  # Native input can fail to reach the page (see docs/reference/testing.md), so what the palette
  # listens to goes to the page as the events themselves: Ctrl+K on the window, and the typing, Enter
  # and arrows on the focused element.
  def shortcut
    page.execute_script("window.dispatchEvent(new KeyboardEvent('keydown', { key: 'k', ctrlKey: true, bubbles: true, cancelable: true }))")
  end

  # A whole press, down and up: a held G only waits for its letter once it comes up.
  def key(name)
    page.execute_script(<<~JS, name)
      const target = document.activeElement || document.body
      for (const type of [ "keydown", "keyup" ]) target.dispatchEvent(new KeyboardEvent(type, { key: arguments[0], bubbles: true, cancelable: true }))
    JS
  end

  def type(text)
    page.execute_script("const field = document.activeElement; field.value = arguments[0]; field.dispatchEvent(new Event('input', { bubbles: true }))", text)
  end

  def click_in_page(selector)
    page.execute_script("document.querySelector(arguments[0]).click()", selector)
  end

  def watch_frames
    page.execute_script(<<~JS)
      window.modalUnderTransition = 0
      const frame = () => {
        const moving = document.documentElement.getAnimations({ subtree: true }).some((animation) => String(animation.effect?.pseudoElement).startsWith("::view-transition"))
        if (moving && document.querySelector("dialog:modal")) window.modalUnderTransition++
        requestAnimationFrame(frame)
      }
      requestAnimationFrame(frame)
    JS
  end

  def assert_dialog_never_under_a_transition
    sleep 0.6
    assert_equal 0, page.evaluate_script("window.modalUnderTransition")
  end

  def focused
    page.driver.browser.switch_to.active_element
  end

  def record_clipboard
    page.execute_script("navigator.clipboard.writeText = (text) => { window.copiedText = text; return Promise.resolve() }")
  end
end
