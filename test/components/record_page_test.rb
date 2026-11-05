require "test_helper"

class RecordPageTest < ViewComponent::TestCase
  test "reading shows the creator once and gives long text and files their own rows" do
    render_preview(:with_owner, from: RecordPagePreview)

    assert_selector "h1", text: "PED-1042"
    assert_selector "header p", text: /Created by Ana Lima on.*Updated/m
    assert_selector "header time", count: 2
    assert_no_selector "dl", text: "Ana Lima"
    assert_equal 1, page.find("dl", text: "Confirm the delivery time.").all("dt").size
    assert_selector "dl", text: /Invoice\s*—/
    assert_selector "a[aria-label='Previous record'][href='/store0000001/orders/1041']"
    assert_selector "a[aria-label='Next record'][href='/store0000001/orders/1043']"
    assert_selector "a[aria-label='Edit'][data-command=Edit]"
    assert_selector "aside kbd", text: "E", exact_text: true
    assert_selector "aside input[readonly][value='GET /api/projects/store0000001/orders/1042']"
  end

  test "reading a model without an owner only shows the timestamps" do
    render_preview(:without_owner, from: RecordPagePreview)
    assert_selector "header p", text: /Created on/
    assert_no_text "Created by"
  end

  test "read only hides editing and deleting" do
    render_preview(:read_only, from: RecordPagePreview)
    assert_no_selector "a[aria-label=Edit], button[aria-label='Record actions']"
    assert_no_selector "aside kbd", exact_text: "E"
    assert_selector "aside kbd", exact_text: "↑ ↓"
  end

  test "editing retains the header and shows errors" do
    render_preview(:validation_error, from: RecordPagePreview)
    assert_selector "h1", text: "PED-1042"
    assert_selector "header time", count: 2
    assert_selector "form button[type=submit]", text: "Save"
    assert_selector "a", text: "Discard"
    assert_selector "#record_title-error", text: "can't be blank"
    assert_no_selector "nav"
    assert_selector "aside kbd", exact_text: "⌘ S"
  end

  test "creation shows only relevant shortcuts" do
    render_preview(:new_record, from: RecordPagePreview)
    assert_selector "h1", text: "New record"
    assert_selector "form button[type=submit]", text: "Create"
    assert_no_selector "header time, aside input[readonly]"
    assert_equal [ "⌘ S", "Esc" ], page.all("aside kbd").map(&:text)
  end
end
