require "test_helper"

class EnvironmentIdentityTest < ViewComponent::TestCase
  ORIGIN = "https://acme.conectar.app"

  test "shows the monogram, the name as a heading, the status and Open in a new tab" do
    render_inline(EnvironmentIdentity.new(organization: organization, origin: ORIGIN, heading: :h1, open_id: "environment-open"))

    assert_selector "span[aria-hidden=true]", text: "A"
    assert_selector "h1", text: "Acme Ltda."
    assert_text "Ready"
    assert_selector "form[action='/handoff/start/acme'][method=post][target=_blank][rel~=noopener] button#environment-open", text: "Open environment"
    assert_no_selector "[style]"
  end

  test "the address is the host and Open can be left out" do
    render_inline(EnvironmentIdentity.new(organization: organization, origin: "http://acme.conectar.localhost:3000", address: true, open: false))

    assert_selector "h2", text: "Acme Ltda."
    assert_text "acme.conectar.localhost:3000"
    assert_no_selector "form"
  end

  test "needs a ready organization and refuses outside classes" do
    assert_raises(ArgumentError) { EnvironmentIdentity.new(organization: Platform::Organization.new(name: "Acme", status: "processing"), origin: ORIGIN) }
    assert_raises(ArgumentError) { EnvironmentIdentity.new(organization: organization, origin: ORIGIN, class: "mt-2") }
  end

  private
  def organization = Platform::Organization.new(name: "Acme Ltda.", slug: "acme", plan: "test", status: "success")
end
