require "test_helper"

class PeopleHelperTest < ActionView::TestCase
  NOW = Time.zone.local(2026, 10, 31, 15, 0)

  test "says when a person last showed up" do
    assert_equal "never signed in", last_access_label(nil, now: NOW)
    assert_equal "now", last_access_label(NOW - 20.seconds, now: NOW)
    assert_equal "12 min ago", last_access_label(NOW - 12.minutes, now: NOW)
    assert_equal "3 h ago", last_access_label(NOW - 3.hours, now: NOW)
    assert_equal "yesterday", last_access_label(NOW - 1.day, now: NOW)
    assert_equal "2026-10-20", last_access_label(Time.zone.local(2026, 10, 20, 9), now: NOW)
  end
end
