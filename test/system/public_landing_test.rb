require "application_system_test_case"

class PublicLandingTest < ApplicationSystemTestCase
  test "the illustration initializes and the fictional order stays in sync through a language change" do
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "no-preference" } ])
    visit root_path

    assert_selector "h1[aria-label='Keep your data in order.']"
    assert_selector "[data-landing-ascii-target=canvas]:not([hidden])"
    canvas = find("[data-landing-ascii-target=canvas]")
    assert_operator canvas[:width].to_i, :>, 0

    cell = find("[data-landing-order-target=cell]")
    initial_color = page.evaluate_script("getComputedStyle(arguments[0]).backgroundColor", cell)
    find_button("Order #1041 status").send_keys(:arrow_up)
    assert_selector "#landing-order-status-panel:popover-open"
    find("#landing-order-status-panel [data-status=enviado]").click
    assert_selector ".landing-record-status-line", text: /"status": "enviado"/
    timestamp = find("[data-landing-order-target=updatedAt]").text
    assert_match(/\A"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z"\z/, timestamp)
    assert_in_delta Time.now.to_f, Time.iso8601(JSON.parse(timestamp)).to_f, 5
    animations = page.evaluate_async_script(<<~JS, cell)
      const done = arguments[arguments.length - 1]
      const animations = arguments[0].getAnimations()
      Promise.all(animations.map(animation => animation.finished)).then(() => done(animations.length))
    JS
    assert_operator animations, :>, 0
    assert_equal initial_color, page.evaluate_script("getComputedStyle(arguments[0]).backgroundColor", cell)

    find("footer button[name=locale]").click
    assert_selector "html[lang=pt-BR]"
    assert_selector ".landing-record-status-line", text: /"status": "enviado"/
    assert_equal "Enviado", find_button("Status do pedido #1041").text
    assert_selector "[data-landing-order-target=updatedAt]", exact_text: timestamp
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
  end

  test "the desktop journey keeps the stage pinned while scroll advances all five chapters" do
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "no-preference" } ])
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 1024, height: 640, deviceScaleFactor: 1, mobile: false)
    visit root_path
    assert_selector "[data-journey-ready]"
    assert_no_selector ".landing-journey-window [data-play]"

    page.execute_script("window.journeyBrowserBar = document.querySelector('[data-landing-journey-target=browser] [data-landing-browser-bar]')")

    tops = %w[model publish fill connect track].each_with_index.map do |chapter, index|
      page.execute_script(<<~JS, index)
        const track = document.querySelector('[data-landing-journey-target=track]')
        const stage = document.querySelector('[data-landing-journey-target=stage]')
        const travel = track.offsetHeight - stage.offsetHeight
        const pin = parseFloat(getComputedStyle(stage).top)
        scrollTo({ top: track.getBoundingClientRect().top + scrollY - pin + travel * (arguments[0] + 0.5) / 5, behavior: 'instant' })
      JS
      assert_selector "#landing-tab-#{chapter}[aria-selected=true]"
      if chapter == "connect"
        assert_selector "#landing-panel-connect[aria-hidden=false] [data-landing-terminal]"
        assert_selector "#landing-panel-fill[aria-hidden=true][inert][data-browser-underlay]"
        assert_selector ".landing-journey-window [data-landing-browser-bar]"
      elsif chapter == "track"
        assert_no_selector ".landing-journey-window [data-browser-underlay]"
        assert_no_selector "#landing-panel-connect [data-landing-terminal]"
      end
      page.evaluate_script("document.querySelector('.landing-journey-window').getBoundingClientRect().top")
    end

    tops.drop(1).each { |top| assert_in_delta tops.first, top, 1 }
    assert page.evaluate_script("window.journeyBrowserBar === document.querySelector('[data-landing-journey-target=browser] [data-landing-browser-bar]')")

    find("#landing-tab-fill").click
    assert_selector "#landing-tab-fill[aria-selected=true]"
    %w[connect track].each do |chapter|
      page.execute_script(<<~JS)
        const track = document.querySelector('[data-landing-journey-target=track]')
        const stage = document.querySelector('[data-landing-journey-target=stage]')
        scrollBy({ top: (track.offsetHeight - stage.offsetHeight) / 5, behavior: 'instant' })
      JS
      assert_selector "#landing-tab-#{chapter}[aria-selected=true]"
    end
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
  end

  test "the record demo changes status in view and pauses once the status receives focus" do
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "no-preference" } ])
    visit root_path
    assert_selector ".landing-record-status-line", text: /"status": "em_aberto"/
    page.execute_script("document.querySelector('[data-landing-order-target=demo]').scrollIntoView({ block: 'center', behavior: 'instant' })")
    assert_selector ".landing-record-status-line", text: /"status": "pago"/, wait: 8
    timestamp = JSON.parse(find("[data-landing-order-target=updatedAt]").text)
    assert_in_delta Time.now.to_f, Time.iso8601(timestamp).to_f, 5

    find_button("Order #1041 status").send_keys(:arrow_down)
    assert_selector "#landing-order-status-panel:popover-open"
    find("#landing-order-status-panel [data-status=entregue]").click
    assert_selector ".landing-record-status-line", text: /"status": "entregue"/
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
  end
end
