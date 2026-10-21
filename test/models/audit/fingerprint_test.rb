require "test_helper"

class Audit::FingerprintTest < ActiveSupport::TestCase
  test "is stable and ignores case and surrounding spaces, so attempts on the same address group" do
    assert_equal Audit::Fingerprint.of("ada@example.com"), Audit::Fingerprint.of("  ADA@Example.com ")
  end

  test "differs per text and never contains it" do
    one = Audit::Fingerprint.of("ada@example.com")

    assert_not_equal one, Audit::Fingerprint.of("bob@example.com")
    assert_match(/\A\h{32}\z/, one)
    assert_no_match(/ada|example/, one)
  end
end
