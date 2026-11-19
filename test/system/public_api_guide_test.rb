require "application_system_test_case"

# The public API guide's JS: the request and response selectors, Copy, the search and "On this page".
class PublicApiGuideTest < ApplicationSystemTestCase
  test "the selectors switch the example, by click and by arrows, and Copy copies the visible one" do
    visit docs_path(section: "authentication")
    record_clipboard

    within "#request" do
      assert_text "Authorization: Bearer $TOKEN"
      click_on "Basic"
      assert_text '-u "$EMAIL:$PASSWORD"'
      assert_no_text "Bearer $TOKEN"

      click_on "Python"
      assert_text "auth=(email, password)"
      assert_selector "[role=tab][aria-selected=true]", text: "Python"

      find("[role=tab][aria-selected=true]", text: "Python").send_keys(:left)
      assert_text "btoa("
      assert_selector "[role=tab][aria-selected=true][tabindex='0']", text: "JS"
      assert_selector "[role=tablist][aria-label=Language] [role=tab][tabindex='0']", count: 1

      click_on "Copy"
      assert_text "Copied"
    end
    copied = evaluate_script("window.copiedText")
    assert_includes copied, "Authorization: `Basic ${btoa(`${email}:${password}`)}`"
    assert_includes copied, "https://exemplo.conectar.localhost/api/projects/loja/pedidos"
  end

  test "on desktop the selectors sit right of the label, 8 px apart and 8 px before Copy, in 44 px headers" do
    [ 1440, 1024 ].each do |width|
      page.current_window.resize_to(width, 900)
      %w[authentication records-create errors].each do |section|
        visit docs_path(section: section)

        panels = panel_boxes
        assert_not_empty panels
        panels.each do |id, box|
          where = "#{section} ##{id} at #{width}"
          assert_equal 44.0, box["header"].round(1), "#{where}: header height"
          assert_operator box["selectors"].first["left"], :>, box["label"] + 24, "#{where}: selectors on the right"
          assert_in_delta 8, box["copy"]["left"] - box["selectors"].last["right"], 1, "#{where}: 8 px before Copy"
          box["selectors"].each_cons(2) { |a, b| assert_in_delta 8, b["left"] - a["right"], 1, "#{where}: 8 px between selectors" }
        end
      end
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "the eight error tabs fit in one row at 1024 and 1440" do
    [ 1024, 1440 ].each do |width|
      page.current_window.resize_to(width, 900)
      visit docs_path(section: "errors")

      assert_selector "#response [role=tab]", count: 8
      assert_no_selector "#response select", visible: true
      scroll, client = evaluate_script("(() => { const row = document.querySelector('#response [role=tablist]').parentElement; return [row.scrollWidth, row.clientWidth] })()")
      assert_operator scroll, :<=, client, "error tabs scroll at #{width}"
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "error tabs move with the arrows and scroll inside the panel" do
    visit docs_path(section: "errors")

    within "#response" do
      assert_selector "[role=tab]", count: 8
      assert_text '"code": "validation"'
      find("[role=tab][aria-selected=true]").send_keys(:right)
      assert_text '"code": "unauthorized"'
      find("[role=tab][aria-selected=true]").send_keys(:end)
      assert_text '"code": "rate_limited"'
      assert_text "Retry-After"
      find("[role=tab][aria-selected=true]").send_keys(:home)
      assert_text '"code": "validation"'
    end
  end

  test "the search filters the navigation and says when nothing matches" do
    visit docs_path

    within "nav[aria-label='Guide sections']" do
      fill_in "Search the guide", with: "pagi"
      assert_link "Pagination"
      assert_no_link "Errors"
      assert_no_text "No matches"

      fill_in "Search the guide", with: "zzz"
      assert_text "No matches"
      assert_no_link "Pagination"
    end
  end

  test "the search announces how many sections are left, or that none is, and nothing when cleared" do
    visit docs_path

    within "nav[aria-label='Guide sections']" do
      status = "p[role=status][aria-live=polite]"
      assert_selector status, visible: :all, exact_text: ""
      fill_in "Search the guide", with: "pagi"
      assert_selector status, visible: :all, exact_text: "1 section"
      fill_in "Search the guide", with: "at"
      assert_selector status, visible: :all, exact_text: /\A\d+ sections\z/
      assert_equal all("li a", visible: true).size.to_s, find(status, visible: :all).text(:all).to_i.to_s
      fill_in "Search the guide", with: "zzz"
      assert_selector status, visible: :all, exact_text: "No matches"
      fill_in "Search the guide", with: ""
      assert_selector status, visible: :all, exact_text: ""
    end
  end

  test "below lg, On this page opens the chosen section" do
    page.current_window.resize_to(375, 812)
    visit docs_path

    select "Getting started · Errors", from: "On this page"
    assert_current_path "/docs/errors"
    assert_selector "h1", text: "Errors"
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "below lg, the arrows in On this page only move the choice; Enter opens it, leaving puts the current back" do
    page.current_window.resize_to(375, 812)
    visit docs_path(section: "authentication")
    select = find("select", id: /-select\z/)

    select.send_keys(:down)
    assert_equal "/docs/envelope", select.value
    select.send_keys(:down)
    assert_equal "/docs/pagination", select.value
    sleep 0.3
    assert_current_path "/docs/authentication"

    execute_script("arguments[0].blur()", select)
    assert_equal "/docs/authentication", select.value

    select.send_keys(:down, :enter)
    assert_current_path "/docs/envelope"
    assert_selector "h1", text: "Envelope"
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "below lg, Tab out of On this page does not stop a later pointer pick from opening the section" do
    page.current_window.resize_to(375, 812)
    visit docs_path(section: "authentication")
    select = find("select", id: /-select\z/)

    execute_script("arguments[0].focus()", select)
    native_keys(:tab)
    assert_no_selector "select:focus"
    native_keys [ :shift, :tab ]
    execute_script("arguments[0].focus()", select)
    native_keys(:tab)

    # A pointer pick: the value changes and `change` fires with no key in between.
    execute_script("arguments[0].focus(); arguments[0].value = '/docs/envelope'; arguments[0].dispatchEvent(new Event('change', { bubbles: true }))", select)
    assert_current_path "/docs/envelope"
    assert_selector "h1", text: "Envelope"
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "when copying fails, Copy shows it for 2 s in the same box: the label from lg, the warning icon below" do
    { 1440 => true, 375 => false }.each do |width, label|
      page.current_window.resize_to(width, 900)
      visit docs_path(section: "token")
      execute_script("navigator.clipboard.writeText = () => Promise.reject(new DOMException('denied', 'NotAllowedError'))")

      within "#request" do
        button = find("button[data-action='clipboard#copy']")
        idle = copy_box
        button.click
        failed = find("[data-clipboard-target=failed]")
        assert_selector "[data-clipboard-target=status]", visible: :all, exact_text: "Could not copy"
        if label
          assert_equal "Could not copy", failed.text
          assert_no_selector "[data-clipboard-target=failed] svg", visible: true
        else
          assert_selector "[data-clipboard-target=failed] svg", visible: true
          assert_operator evaluate_script("document.querySelector('#request [data-clipboard-target=failed] .max-lg\\\\:sr-only').getBoundingClientRect().width"), :<=, 1
          assert_equal idle, copy_box, "the box changed at #{width}"
        end
        assert_equal [ idle[1], idle[3] ], copy_box.values_at(1, 3), "top and height at #{width}"
        assert_no_selector "[data-clipboard-target=idle]", visible: true

        assert_selector "[data-clipboard-target=idle]", visible: true, wait: 3
        assert_no_selector "[data-clipboard-target=failed]", visible: true
        assert_equal idle, copy_box
      end
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "contrast in light and dark: the graphite band's text and focus rings, the navigation, the badge and the note" do
    page.current_window.resize_to(1440, 900)
    %w[light dark].each do |scheme|
      page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
      visit docs_path(section: "token")

      texts, rings = contrasts
      assert_operator texts.size, :>=, 12, "#{scheme}: measured #{texts.keys}"
      texts.each { |name, ratio| assert_operator ratio, :>=, 4.5, "#{scheme}: #{name} text #{ratio}:1" }
      assert_equal %w[region tab], rings.keys.sort, "#{scheme}: rings measured"
      rings.each { |name, ratio| assert_operator ratio, :>=, 3, "#{scheme}: #{name} focus ring #{ratio}:1" }
    end
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
    page.current_window.resize_to(1400, 1400)
  end

  test "below lg the response select switches the JSON, the note and Copy, and the tabs follow on desktop" do
    page.current_window.resize_to(375, 812)
    visit docs_path(section: "records-show")
    record_clipboard

    within "#response" do
      assert_no_selector "[role=tablist]", visible: true
      select "403", from: "Response code"
      assert_text '"code": "forbidden"'
      assert_no_text '"id": 1042'
      assert_equal "warning", find("[data-dot]", visible: :all)["data-tone"]
      find("button[data-action='clipboard#copy']").click
    end
    assert_includes evaluate_script("window.copiedText"), '"code": "forbidden"'

    page.current_window.resize_to(1440, 900)
    within "#response" do
      assert_selector "[role=tab][aria-selected=true][tabindex='0']", text: "403"
      assert_selector "[role=tab][aria-selected=true]", count: 1
      click_on "404"
      assert_text '"code": "not_found"'
    end
    page.current_window.resize_to(375, 812)
    assert_equal "1", evaluate_script("document.querySelector('#response select').value")
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "deleting starts on 204 with only the note and Copy off; another code turns Copy on" do
    visit docs_path(section: "records-delete")

    within "#response" do
      assert_text "No body."
      assert_no_selector "pre"
      assert_button "Copy", disabled: true
      click_on "409"
      assert_text '"code": "conflict"'
      assert_button "Copy", disabled: false
    end
    within("#request") { assert_no_text "json()" }
  end

  test "a field key marks its lines in the examples, a marked line marks the key, and switching keeps the mark" do
    page.current_window.resize_to(1440, 900)
    visit docs_path(section: "records-create")

    within("aside") { find("button[data-key=codigo]").click }
    assert_selector "aside button[data-key=codigo][aria-pressed=true]"
    assert_selector "#request [data-field-key=codigo][data-marked]", visible: true
    assert_selector "#response [data-field-key=codigo][data-marked]", visible: true
    assert_no_selector "[data-marked]:not([data-field-key=codigo])", visible: :all
    marked = evaluate_script(<<~JS)
      (() => { const line = document.querySelector("#request [data-field-key=codigo]:not([hidden] *)");
               return [getComputedStyle(line).backgroundColor, getComputedStyle(line.querySelector("b")).color] })()
    JS
    assert(marked.none? { |color| color == "rgba(0, 0, 0, 0)" }, "marked line has a background and a coloured key: #{marked}")

    within("#request") { click_on "Python" }
    assert_selector "#request [data-field-key=codigo][data-marked]", visible: true, text: "PED-1043"

    find("#response [data-field-key=status]", visible: true).click
    assert_selector "aside button[data-key=status][aria-pressed=true]"
    assert_selector "aside button[aria-pressed=true]", count: 1
    assert_no_selector "[data-field-key=codigo][data-marked]", visible: :all

    within("aside") { find("button[data-key=status]").click }
    assert_no_selector "aside button[aria-pressed=true]"
    assert_no_selector "[data-marked]", visible: :all
  end

  test "the fields column opens and closes from the keyboard; closed, its fields leave the Tab order" do
    page.current_window.resize_to(1440, 900)
    visit docs_path(section: "records-list")

    toggle = find("aside h2 button[aria-expanded=true]")
    assert_selector "#fields-list button", count: 11
    toggle.send_keys(:enter)
    assert_selector "aside h2 button[aria-expanded=false]"
    assert_selector "#fields-list[hidden]", visible: :all
    assert_no_selector "#fields-list button", visible: true
    caret = "getComputedStyle(document.querySelector('aside h2 button span:last-child')).rotate"
    20.times { break if evaluate_script(caret) == "-90deg"; sleep 0.05 }
    assert_equal "-90deg", evaluate_script(caret), "closed: the caret turns right"
    toggle.send_keys(:space)
    assert_selector "aside h2 button[aria-expanded=true]"
    assert_selector "#fields-list button", count: 11

    page.current_window.resize_to(375, 812)
    visit docs_path(section: "records-list")
    assert_selector "aside h2 button[aria-expanded=false]"
    assert_no_selector "#fields-list button", visible: true
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "records-list layout: three columns from 1280, fields below the examples at 1100, after them at 375" do
    { 1440 => :side, 1280 => :side, 1100 => :below, 375 => :below }.each do |width, place|
      page.current_window.resize_to(width, 900)
      visit docs_path(section: "records-list")

      box = evaluate_script(<<~JS)
        (() => { const r = (e) => e.getBoundingClientRect();
          const aside = document.querySelector("aside"), panel = document.querySelector("#response"), nav = document.querySelector("nav[aria-label='Guide sections']");
          return { aside_left: r(aside).left, aside_top: r(aside).top, aside_width: r(aside).width, panel_right: r(panel).right, panel_bottom: r(panel).bottom,
                   nav_width: nav.offsetParent ? r(nav).width : 0, toggle_top: r(aside.querySelector("h2 button")).top,
                   border_top: parseFloat(getComputedStyle(aside).borderTopWidth), page: document.documentElement.scrollWidth, view: innerWidth } })()
      JS
      where = "at #{width}"
      assert_operator box["page"], :<=, box["view"], "no sideways scroll #{where}"
      if place == :side
        assert_in_delta 328, box["aside_width"], 0.5, where
        assert_in_delta 232, box["nav_width"], 0.5, where
        assert_operator box["aside_left"], :>=, box["panel_right"], where
      else
        assert_operator box["aside_top"], :>=, box["panel_bottom"], where
        assert_equal 1, box["border_top"], "hairline above the fields #{where}"
        if width == 1100
          assert_in_delta 24, box["aside_top"] - box["panel_bottom"], 0.5, "24 px before the hairline #{where}"
          assert_in_delta 24, box["toggle_top"] - box["aside_top"] - 1, 0.5, "24 px after the hairline #{where}"
        end
      end
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "the search filters the records items too" do
    visit docs_path(section: "records-list")

    within "nav[aria-label='Guide sections']" do
      fill_in "Search the guide", with: "upda"
      assert_link "Update"
      assert_no_link "Delete"
      assert_no_link "Errors"
    end
  end

  test "the footer's theme button turns the whole guide to the other theme, from the system's too, and it stays after a reload" do
    page.current_window.resize_to(1440, 900)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: "light" } ])
    visit docs_path(section: "records-list")
    assert_no_selector "html[data-theme]", visible: :all

    within("footer") { find("button[name=appearance][value=dark]").click }
    assert_selector "html[data-theme=conectar-dark]", visible: :all
    assert_current_path "/docs/records-list"
    assert_equal "rgb(18, 19, 17)", evaluate_script("getComputedStyle(document.body).backgroundColor"), "the page is dark"
    within("footer") do
      assert_selector "button[name=appearance][value=light][aria-label='Switch to the light theme']", visible: true
      assert_no_selector "button[name=appearance][value=dark]", visible: true
    end

    visit docs_path(section: "records-list")
    assert_selector "html[data-theme=conectar-dark]", visible: :all

    within("footer") { find("button[name=appearance][value=light]").click }
    assert_selector "html[data-theme=conectar]", visible: :all
    refresh
    assert_selector "html[data-theme=conectar]", visible: :all
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
    page.current_window.resize_to(1400, 1400)
  end

  test "the language button switches between pt-BR and en and the choice stays after a reload" do
    visit docs_path(section: "errors")
    assert_selector "html[lang=en]", visible: :all

    within("footer") do
      assert_selector "button[name=locale]", text: "EN"
      find("button[name=locale]").click
    end
    assert_selector "html[lang=pt-BR]", visible: :all
    assert_current_path "/docs/errors"
    assert_selector "h1", text: "Erros"
    within("footer") { assert_selector "button[name=locale]", text: "PT" }

    refresh
    assert_selector "h1", text: "Erros"
    within("footer") { find("button[name=locale]").click }
    assert_selector "h1", text: "Errors"
  end

  test "theme and language apply in place: no page reload, the scroll stays, and the focus stays on the button" do
    page.current_window.resize_to(1440, 900)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: "light" } ])
    visit docs_path(section: "records-list")
    execute_script("window.samePage = true; scrollTo(0, document.documentElement.scrollHeight)")
    scrolled = evaluate_script("scrollY")
    assert_operator scrolled, :>, 300

    find("footer button[name=appearance][value=dark]").click
    assert_selector "html[data-theme=conectar-dark]", visible: :all
    assert_selector "footer button[name=appearance][value=light]", visible: true
    assert evaluate_script("window.samePage"), "the theme did not reload the page"
    assert_in_delta scrolled, evaluate_script("scrollY"), 1, "the theme keeps the scroll"
    assert evaluate_script("document.activeElement.matches('footer button[name=appearance][value=light]')"), "the focus moves to the button on screen"

    find("footer button[name=locale]").click
    assert_selector "html[lang=pt-BR]", visible: :all
    assert_selector "h1", text: "Listar"
    assert evaluate_script("window.samePage"), "the language did not reload the page"
    assert_operator evaluate_script("scrollY"), :>, scrolled - 100, "the language keeps the scroll"
    assert evaluate_script("document.activeElement.matches('footer button[name=locale]')"), "the focus stays on the language button"
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
    page.current_window.resize_to(1400, 1400)
  end

  test "in the open menu sheet, theme and language apply and the sheet stays open" do
    page.current_window.resize_to(375, 812)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: "light" } ])
    visit docs_path(section: "token")
    menu = find("header button[aria-controls=public-menu]")
    menu.click

    within("dialog#public-menu[open]") { find("button[name=appearance][value=dark]").click }
    assert_selector "html[data-theme=conectar-dark]", visible: :all
    within("dialog#public-menu[open]") { find("button[name=locale]").click }
    assert_selector "html[lang=pt-BR]", visible: :all
    assert_selector "dialog#public-menu[open]", text: "Criar conta"
    assert_equal "true", menu["aria-expanded"]
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
    page.current_window.resize_to(1400, 1400)
  end

  test "when saving fails, the theme goes back to the one before and a toast says so; the language stays" do
    page.current_window.resize_to(1440, 900)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: "light" } ])
    visit docs_path(section: "errors")
    assert_no_selector "html[data-theme]", visible: :all
    # A value off the list rides along with each form's own field, so the server answers 422 and saves nothing.
    execute_script(<<~JS)
      const [ theme, language ] = document.querySelectorAll("footer form")
      theme.insertAdjacentHTML("beforeend", '<input type="hidden" name="locale" value="xx">')
      language.insertAdjacentHTML("beforeend", '<input type="hidden" name="appearance" value="blue">')
    JS

    find("footer button[name=appearance][value=dark]").click
    assert_selector "#toasts [role=status], #toasts [role=alert]", text: "Could not save the preference. Try again."
    assert_no_selector "html[data-theme]", visible: :all
    assert_selector "footer button[name=appearance][value=dark]", visible: true
    assert evaluate_script("document.activeElement.matches('footer button[name=appearance][value=dark]')"), "the focus goes back to the button on screen"

    execute_script("document.querySelectorAll('#toasts [data-flash]').forEach((toast) => toast.remove())")
    find("footer button[name=locale]").click
    assert_selector "#toasts [role=alert]", text: "Could not save the preference. Try again."
    assert_selector "html[lang=en]", visible: :all
    assert_selector "h1", text: "Errors"

    refresh
    assert_no_selector "html[data-theme]", visible: :all
    assert_selector "html[lang=en]", visible: :all
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
    page.current_window.resize_to(1400, 1400)
  end

  test "the guide navigation's right hairline runs as far down as the frame's left one, in light and dark" do
    [ [ 1440, "light" ], [ 1440, "dark" ], [ 1100, "light" ] ].each do |width, scheme|
      page.current_window.resize_to(width, 900)
      page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
      %w[records-delete authentication records-list].each do |section|
        visit docs_path(section: section)
        main, nav, left, right = evaluate_script(<<~JS)
          (() => {
            const main = document.querySelector("main"), nav = document.querySelector("nav[aria-label='Guide sections']")
            return [ main.getBoundingClientRect().bottom, nav.getBoundingClientRect().bottom,
                     getComputedStyle(main).borderLeftColor, getComputedStyle(nav).borderRightColor ]
          })()
        JS
        where = "#{section} at #{width} #{scheme}"
        assert_in_delta main, nav, 1, "#{where}: the navigation's hairline ends with the container"
        assert_equal left, right, "#{where}: same hairline color"
      end
    end
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
    page.current_window.resize_to(1400, 1400)
  end

  test "on a short page the navigation and the content fill the viewport, so the footer is one scroll away" do
    [ [ 1440, 900 ], [ 375, 812 ] ].each do |width, height|
      page.current_window.resize_to(width, height)
      visit docs_path(section: "records-delete")
      top, height = evaluate_script("[ document.querySelector('footer').getBoundingClientRect().top, innerHeight ]")
      assert_operator top, :>=, height - 1, "at #{width}: the footer starts below the fold"
      assert_operator top, :<=, height + 1, "at #{width}: right below it, with no gap" if width == 1440
    end
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "signed in, the buttons change the account, which the account page shows" do
    user = platform_users(:one)
    visit login_path
    fill_labeled "Email", with: user.email
    fill_labeled "Password", with: "password"
    activate "Log in"
    assert_current_path dashboard_path
    visit docs_path
    within("body > div > header") { assert_link "Dashboard" }

    within("footer") { find("button[name=locale]").click }
    assert_selector "html[lang=pt-BR]", visible: :all
    assert_equal "pt-BR", user.reload.locale
    assert_empty page.driver.browser.manage.all_cookies.select { |cookie| %w[locale appearance].include?(cookie[:name]) }
  end

  test "below md the menu opens a full sheet, closes by its button and by Esc, and the focus goes back to the button" do
    page.current_window.resize_to(375, 812)
    visit docs_path(section: "token")
    menu = find("header button[aria-controls=public-menu]")
    assert_equal "false", menu["aria-expanded"]
    assert_equal [ 44, 44 ], evaluate_script("(() => { const r = arguments[0].getBoundingClientRect(); return [r.width, r.height].map(Math.round) })()", menu)
    assert_equal 56, evaluate_script("Math.round(document.querySelector('header > div').getBoundingClientRect().height)")

    menu.click
    within("dialog#public-menu[open]") do
      sheet = evaluate_script("(() => { const r = document.querySelector('#public-menu').getBoundingClientRect(); return [r.width, r.height, document.documentElement.clientWidth, innerHeight].map(Math.round) })()")
      assert_equal sheet.last(2), sheet.first(2), "the sheet fills the viewport"
      %w[Product API Pricing Docs Log\ in Create\ account].each { |label| assert_link label }
      click_on "Close menu"
    end
    assert_no_selector "dialog#public-menu[open]", visible: :all
    assert_equal "false", menu["aria-expanded"]
    assert evaluate_script("document.activeElement === arguments[0]", menu), "focus back on the menu button"

    menu.click
    assert_selector "dialog#public-menu[open]"
    assert_equal "true", menu["aria-expanded"]
    native_keys(:escape)
    assert_no_selector "dialog#public-menu[open]", visible: :all
    assert_equal "false", menu["aria-expanded"]
    assert evaluate_script("document.activeElement === arguments[0]", menu), "focus back on the menu button after Esc"
  ensure
    page.current_window.resize_to(1400, 1400)
  end

  test "desktop frame: 64 px navigation, 1248 px container with hairlines, Tab order skip, navigation, guide, footer, rings and AA footer" do
    page.current_window.resize_to(1440, 900)
    %w[light dark].each do |scheme|
      page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
      visit docs_path(section: "records-list")

      box = evaluate_script(<<~JS)
        (() => { const main = document.querySelector("main"), bar = document.querySelector("header > div"), style = getComputedStyle(main);
                 return { bar: bar.getBoundingClientRect().height, sticky: getComputedStyle(document.querySelector("header")).position,
                          main: main.getBoundingClientRect().width, left: style.borderLeftWidth, right: style.borderRightWidth,
                          bar_left: getComputedStyle(bar).borderLeftWidth, page: document.documentElement.scrollWidth <= innerWidth } })()
      JS
      assert_equal [ 64, "sticky", 1248, "1px", "1px", "1px", true ], box.values_at("bar", "sticky", "main", "left", "right", "bar_left", "page"), scheme

      regions = evaluate_script(<<~JS)
        [...document.querySelectorAll("a[href], button, input, select, [tabindex]")]
          .filter((n) => n.tabIndex >= 0 && !n.disabled && (n.getClientRects().length || n.matches("a[href='#main']")) && !n.closest("dialog:not([open]), [hidden]"))
          .map((n) => n.matches("a[href='#main']") ? "skip" : n.closest("main") ? "guide" : n.closest("header") ? "nav" : n.closest("footer") ? "footer" : "other")
      JS
      assert_equal %w[skip nav guide footer], regions.chunk_while { |a, b| a == b }.map(&:first), scheme

      rings = evaluate_script(<<~JS)
        [...document.querySelectorAll("header > div a, header > div button, footer a, footer button")].filter((n) => n.getClientRects().length).map((n) => {
          n.focus(); const style = getComputedStyle(n), shown = n.matches(":focus-visible") && style.outlineStyle === "solid" && style.outlineWidth === "2px"; n.blur()
          return shown ? null : n.outerHTML.slice(0, 80) }).filter(Boolean)
      JS
      assert_empty rings, "#{scheme}: no focus ring on"

      footer_contrast(scheme).each { |text, ratio| assert_operator ratio, :>=, 4.5, "#{scheme}: footer #{text} #{ratio}:1" }
    end
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
    page.current_window.resize_to(1400, 1400)
  end

  private
    # The WCAG contrast of every text in the footer over the graphite band.
    def footer_contrast(scheme)
      ratios = evaluate_script(<<~JS)
        (() => {
          const ctx = document.createElement("canvas").getContext("2d", { willReadFrequently: true })
          const rgb = (color) => { ctx.clearRect(0, 0, 1, 1); ctx.fillStyle = color; ctx.fillRect(0, 0, 1, 1); return [ ...ctx.getImageData(0, 0, 1, 1).data ].slice(0, 3) }
          const lum = (c) => c.map((v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4 }).reduce((s, v, i) => s + v * [ 0.2126, 0.7152, 0.0722 ][i], 0)
          const ratio = (a, b) => { const [ x, y ] = [ lum(a), lum(b) ].sort((p, q) => q - p); return Math.round((x + 0.05) / (y + 0.05) * 100) / 100 }
          const band = rgb(getComputedStyle(document.querySelector("footer")).backgroundColor)
          return [ ...document.querySelectorAll("footer p, footer h2, footer a, footer button") ].filter((n) => n.getClientRects().length)
            .map((n) => [ n.textContent.trim() || n.getAttribute("aria-label"), ratio(rgb(getComputedStyle(n).color), band) ])
        })()
      JS
      assert_operator ratios.size, :>=, 12, "#{scheme}: measured #{ratios}"
      ratios
    end

    # Per panel: label right edge, the visible selectors (tab list or select box) and Copy.
    def panel_boxes
      evaluate_script(<<~JS)
        (() => Object.fromEntries(["request", "response"].map((id) => document.getElementById(id)).filter(Boolean).map((panel) => {
          const header = panel.querySelector("[class*=border-b]");
          const box = (e) => { const r = e.getBoundingClientRect(); return { left: r.left, right: r.right, top: r.top } };
          const shown = [...header.querySelectorAll("[role=tablist], select")].filter((e) => e.getClientRects().length && e.offsetParent)
            .map((e) => box(e.tagName === "SELECT" ? e.parentElement : e)).filter((b) => Math.abs(b.top - header.getBoundingClientRect().top) < 30);
          return [panel.id, { header: header.getBoundingClientRect().height, label: header.firstElementChild.getBoundingClientRect().right,
                              selectors: shown, copy: box(panel.querySelector("button[data-action='clipboard#copy']")) }];
        })))()
      JS
    end

    # [ left, top, width, height ] of the request panel's Copy, rounded.
    def copy_box
      evaluate_script("(() => { const r = document.querySelector(\"#request button[data-action='clipboard#copy']\").getBoundingClientRect(); " \
                      "return [ r.left, r.top, r.width, r.height ].map(Math.round) })()")
    end

    # WCAG contrast of each text against the background it sits on (backgrounds composed up the tree,
    # any CSS color read through a canvas), and of each focus ring against the graphite band.
    def contrasts
      evaluate_script(<<~JS)
        (() => {
          const ctx = document.createElement("canvas").getContext("2d", { willReadFrequently: true })
          const rgba = (color) => {
            ctx.clearRect(0, 0, 1, 1); ctx.fillStyle = "#000"; ctx.fillStyle = color; ctx.fillRect(0, 0, 1, 1)
            const [ r, g, b, a ] = ctx.getImageData(0, 0, 1, 1).data
            return [ r, g, b, a / 255 ]
          }
          const over = (top, bottom) => [ 0, 1, 2 ].map((i) => top[i] * top[3] + bottom[i] * (1 - top[3])).concat(1)
          const background = (node) => {
            const layers = []
            for (let n = node; n; n = n.parentElement) {
              const color = rgba(getComputedStyle(n).backgroundColor)
              if (color[3] > 0) layers.push(color)
              if (color[3] >= 1) break
            }
            return layers.reduceRight((bottom, top) => over(top, bottom), [ 255, 255, 255, 1 ])
          }
          const luminance = (c) => c.slice(0, 3).map((v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4 })
            .reduce((sum, v, i) => sum + v * [ 0.2126, 0.7152, 0.0722 ][i], 0)
          const ratio = (a, b) => { const [ x, y ] = [ luminance(a), luminance(b) ].sort((p, q) => q - p); return Math.round((x + 0.05) / (y + 0.05) * 100) / 100 }
          const text = (node) => { const bg = background(node); return ratio(over(rgba(getComputedStyle(node).color), bg), bg) }
          const shown = (selector) => [ ...document.querySelectorAll(selector) ].find((n) => n.getClientRects().length && n.offsetParent)

          const texts = {}
          const measure = (name, selector) => { const node = shown(selector); if (node) texts[name] = text(node) }
          ;[ "request", "response" ].forEach((id) => {
            const panel = "#" + id
            measure(id + " label", panel + " [class*=border-b] > span.me-auto")
            measure(id + " active tab", panel + " [role=tab][aria-selected=true]")
            measure(id + " inactive tab", panel + " [role=tab][aria-selected=false]")
            measure(id + " code", panel + " [data-ui--code-panel-target=variant]:not([hidden]) pre code > span")
            measure(id + " note", panel + " [data-ui--code-panel-target=variant]:not([hidden]) p")
            measure(id + " Copy", panel + " button[data-action='clipboard#copy']")
          })
          const nav = "nav[aria-label='Guide sections'] "
          measure("current item", nav + "a[aria-current=page]")
          measure("item", nav + "a:not([aria-current])")
          measure("method badge", nav + "a span")
          measure("group", nav + "div > span")
          measure("[+] note", "h1 ~ p:has(> span[aria-hidden])")

          const rings = {}
          const ring = (name, selector) => {
            const node = shown(selector); node.focus()
            if (node.matches(":focus-visible")) rings[name] = ratio(rgba(getComputedStyle(node).outlineColor), background(node.closest("section")))
            node.blur()
          }
          ring("tab", "#request [role=tab][aria-selected=false]")
          ring("region", "#request [role=region]")
          return [ texts, rings ]
        })()
      JS
    end

    def record_clipboard
      execute_script("navigator.clipboard.writeText = (text) => { window.copiedText = text; return Promise.resolve() }")
    end
end
