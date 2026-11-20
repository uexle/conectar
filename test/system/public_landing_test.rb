require "application_system_test_case"

class PublicLandingTest < ApplicationSystemTestCase
  test "the illustration initializes and the fictional order stays in sync through a language change" do
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-reduced-motion", value: "no-preference" } ])
    visit root_path

    assert_selector "h1[aria-label='Keep your operations data in order.']"
    assert_selector "[data-landing-ascii-target=canvas]:not([hidden])"
    canvas = find("[data-landing-ascii-target=canvas]")
    assert_operator canvas[:width].to_i, :>, 0

    select "Shipped", from: "Order #1041 status"
    assert_selector "[data-landing-order-target=json]", text: /"status": "enviado"/

    find("footer button[name=locale]").click
    assert_selector "html[lang=pt-BR]"
    assert_selector "[data-landing-order-target=json]", text: /"status": "enviado"/
    assert_equal "Enviado", find_field("Status do pedido #1041").find("option:checked").text
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
  end
end
