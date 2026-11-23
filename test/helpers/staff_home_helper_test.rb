require "test_helper"

class StaffHomeHelperTest < ActionView::TestCase
  include ActivityHelper

  test "feed keeps summary and result while leaving metadata out" do
    event = Platform::AuditEvent.new(id: 9, created_at: Time.current, action: "request.denied", actor_label: "Rita", outcome: "denied", source: "web", metadata: { private: "hidden" })
    row = staff_home_feed([ event ]).sole
    assert_equal activity_sentence(event), row[:text]
    assert_equal staff_audit_events_path(record: 9), row[:href]
    assert_equal I18n.t("activity.outcomes.denied"), row[:outcome]
    assert_equal :warning, row[:tone]
    assert_not row.key?(:metadata)
    event.assign_attributes(actor_label: "system", outcome: "success")
    row = staff_home_feed([ event ]).sole
    assert_nil row[:actor]
    assert_nil row[:outcome]
  end
end
