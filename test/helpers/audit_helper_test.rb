require "test_helper"

class AuditHelperTest < ActionView::TestCase
  test "an attribute diff becomes labelled rows with the missing side as a dash" do
    event = Platform::AuditEvent.new(auditable_type: "Platform::User", diff: { "first_name" => [ "Ana", "Anna" ], "locale" => [ nil, "pt-BR" ] })

    kind, rows = audit_diff(event)

    assert_equal :attributes, kind
    assert_equal [ { label: "First name", from: "Ana", to: "Anna" }, { label: "Language", from: "—", to: "pt-BR" } ], rows
  end

  test "a replaced set keeps only the sides that have something" do
    event = Platform::AuditEvent.new(auditable_type: "Platform::Role", diff: { "added" => [ "emails:read" ], "removed" => [] })

    assert_equal [ :set, { added: [ "emails:read" ] } ], audit_diff(event)
  end

  test "an unknown auditable type falls back to a humanized attribute" do
    event = Platform::AuditEvent.new(auditable_type: "Gone::Model", diff: { "display_name" => [ "a", "b" ] })

    assert_equal "Display name", audit_diff(event).last.first[:label]
  end

  test "no diff, nothing to show" do
    assert_equal [ nil, nil ], audit_diff(Platform::AuditEvent.new)
  end
end
