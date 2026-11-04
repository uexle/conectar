require "test_helper"

class JobProgressTest < ViewComponent::TestCase
  test "running is a polite, busy status with a turning ring" do
    render_inline(JobProgress.new(state: :running, title: "Importing orders", id: "import-progress"))

    assert_selector "div#import-progress[role=status][aria-live=polite][aria-busy=true][data-state=running]", text: "Importing orders"
    assert_selector "span[aria-hidden=true].motion-safe\\:animate-spin"
    assert_no_selector "svg"
  end

  test "succeeded is a polite status with a check, no longer busy" do
    render_inline(JobProgress.new(state: :succeeded, title: "Imported", detail: "120 records"))

    assert_selector "div[role=status][aria-live=polite][data-state=succeeded]:not([aria-busy])", text: /Imported\s+120 records/
    assert_selector "svg.text-ui-success[aria-hidden=true]"
    assert_no_selector ".animate-spin"
  end

  test "failed is an alert with the reason under the title" do
    render_inline(JobProgress.new(state: :failed, title: "Import failed", detail: "Row 3 has no name."))

    assert_selector "div[role=alert][data-state=failed]:not([aria-live]):not([aria-busy])"
    assert_selector "p.font-medium", text: "Import failed"
    assert_selector "p.text-ui-text-2", text: "Row 3 has no name."
    assert_selector "svg.text-ui-danger[aria-hidden=true]"
  end

  test "a blank detail is left out" do
    render_inline(JobProgress.new(state: :failed, title: "Import failed", detail: ""))

    assert_selector "p", count: 1
  end

  test "refuses another state and outside classes" do
    assert_raises(ArgumentError) { JobProgress.new(state: :queued, title: "Waiting") }
    assert_raises(ArgumentError) { JobProgress.new(state: :running, title: "Waiting", class: "mt-2") }
  end
end
