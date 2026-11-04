require "test_helper"
require Rails.root.join(".agents/scripts/belt")

class BeltTest < ActiveSupport::TestCase
  def issue(claim: nil, hold: nil, updated_at: nil)
    { "number" => 1, "updatedAt" => updated_at, "_meta" => { "claim" => claim, "hold" => hold }.compact }
  end

  def entry(by, ago)
    { "by" => by, "at" => (Time.now - ago).iso8601 }
  end

  test "a fresh hold keeps the issue away from the queue" do
    assert held?(issue(hold: entry("local-a", 3600)))
    assert_not stale_hold?(issue(hold: entry("local-a", 3600)))
  end

  test "a hold with no sign from its owner for a day expires" do
    expired = issue(hold: entry("local-a", HOLD_STALE_SECONDS + 60))

    assert_not held?(expired)
    assert stale_hold?(expired)
  end

  test "an issue without hold is neither held nor stale" do
    assert_not held?(issue)
    assert_not stale_hold?(issue)
  end

  test "the owner renews the hold, anyone else does not" do
    meta = { "hold" => entry("local-a", 20 * 3600) }

    renew_hold(meta, "belt-other")
    assert_in_delta 20 * 3600, Time.now - Time.parse(meta["hold"]["at"]), 5

    renew_hold(meta, "local-a")
    assert_in_delta 0, Time.now - Time.parse(meta["hold"]["at"]), 5
  end

  test "renewing without an agent or hold does nothing" do
    meta = { "hold" => {} }

    assert_nothing_raised { renew_hold(meta, "local-a") }
    assert_nothing_raised { renew_hold({}, nil) }
  end

  test "a claim goes stale after four hours" do
    assert claimed?(issue(claim: entry("belt-a", 3600)))
    assert stale_claim?(issue(claim: entry("belt-a", STALE_SECONDS + 60)))
    assert_not claimed?(issue(claim: entry("belt-a", STALE_SECONDS + 60)))
  end

  test "clock skew against GitHub is reported" do
    assert_output(nil, /relógio desta máquina difere do GitHub/) do
      warn_clock_skew(issue(updated_at: (Time.now - 600).iso8601))
    end
    assert_output(nil, "") { warn_clock_skew(issue(updated_at: (Time.now - 5).iso8601)) }
  end
end
