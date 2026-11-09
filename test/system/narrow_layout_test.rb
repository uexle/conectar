require "application_system_test_case"

# The narrow-screen rules of style.md § Painéis, diálogos e faixas, at 390 px: the actions that sit on the
# right on desktop stay on the right (never on the left, centred or full width), switches line up on the
# right edge, and no page scrolls sideways.
class NarrowLayoutTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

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

  private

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

  def assert_no_sideways_scroll
    assert evaluate_script("document.documentElement.scrollWidth <= window.innerWidth"), "the page scrolls sideways at 390 px"
  end
end
