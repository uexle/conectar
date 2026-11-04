require "test_helper"

class ActivityDiffTest < ViewComponent::TestCase
  test "attribute changes have labelled before and after values, including missing and filtered values" do
    render_preview(:default, from: ActivityDiffPreview)
    @page = nil

    assert_selector "section[aria-label='First name'] dd", text: "Ana"
    assert_selector "section[aria-label='First name'] dd", text: "Anna"
    assert_selector "section[aria-label='Language'] dd", text: "—"
    assert_text "[FILTERED]"
  end

  test "sets distinguish additions and removals with humanized permissions" do
    render_preview(:set, from: ActivityDiffPreview)
    @page = nil

    assert_selector ".sr-only", text: "Added"
    assert_selector ".sr-only", text: "Removed"
    assert_text "emails · read"
    assert_text "roles · read"
  end

  test "structured values and deleted model types keep their recorded meaning and escape HTML" do
    event = Platform::AuditEvent.new(action: "user.updated", auditable_type: "Gone::Model", diff: { "display_name" => [ "<script>bad()</script>", { "historical" => [ "a", "b" ] } ] })
    render_inline(ActivityDiff.new(event:))

    assert_selector "h4", text: "Display name"
    assert_no_selector "script"
    assert_text "<script>bad()</script>"
    assert_text '"historical"'
  end

  test "tenant permissions preserve the project and ownership scope in readable words" do
    event = Organizations::AuditEvent.new(action: "role.permissions_replaced", diff: { "added" => [ "orders:update [sales] (own)" ] })
    render_inline(ActivityDiff.new(event:))
    assert_text "orders · edit · Project sales · their own records"
  end

  test "no diff has an explicit empty state" do
    render_preview(:empty, from: ActivityDiffPreview)
    @page = nil
    assert_text "No changes were recorded"
  end
end
