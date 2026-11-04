require "test_helper"

class BulkBarTest < ViewComponent::TestCase
  test "a hidden toolbar with Edit field, Delete and clear, and a dialog with the in-place columns and their values" do
    render_inline(BulkBar.new(columns: columns, update_url: "/rows/bulk", destroy_url: "/rows/bulk"))

    assert_selector "[data-bulk-selection-target=bar][hidden] [role=toolbar][aria-label='Bulk actions']", visible: :all do
      assert_selector "[data-bulk-selection-target=count]", visible: :all
      assert_selector "button[aria-haspopup=dialog][data-action='bulk-selection#edit']", text: "Edit field", visible: :all
      assert_selector "form[action='/rows/bulk'] input[name=_method][value=delete]", visible: :all
      assert_selector "form[action='/rows/bulk'] [data-bulk-selection-target=ids]", visible: :all
      assert_selector "button[type=submit]", text: "Delete", visible: :all
      assert_selector "button[aria-label='Clear selection'][data-action='bulk-selection#clear']", visible: :all
      assert_selector "kbd", text: "Esc", visible: :all
    end
    assert_selector "dialog form#bulk_edit_form[action='/rows/bulk']", visible: :all do
      assert_selector "select[name=column][data-action='bulk-selection#field'] option", count: 3, visible: :all
      assert_no_selector "option[value=note]", visible: :all
      assert_selector "fieldset[data-column=title]:not([disabled]) input[name='record[title]']", visible: :all
      assert_selector "fieldset[data-column=amount][disabled][hidden] input[type=hidden][name='record[amount]']", visible: :all
      assert_selector "fieldset[data-column=done][disabled] select[name='record[done]'] option[value=true]", text: "Yes", visible: :all
      assert_selector "p#bulk_edit_error[role=alert]", visible: :all
    end
    assert_selector "dialog button[type=submit][form=bulk_edit_form]", text: "Apply", visible: :all
  end

  test "each action only with its path, and nothing without either" do
    render_inline(BulkBar.new(columns: columns, destroy_url: "/rows/bulk"))
    assert_no_selector "button", text: "Edit field", visible: :all
    assert_no_selector "dialog", visible: :all
    assert_selector "button", text: "Delete", visible: :all

    render_inline(BulkBar.new(columns: columns, update_url: "/rows/bulk"))
    assert_selector "button", text: "Edit field", visible: :all
    assert_no_selector "button", text: "Delete", visible: :all

    render_inline(BulkBar.new(columns: columns.last(1), update_url: "/rows/bulk"))
    assert_no_selector "[role=toolbar]", visible: :all
  end

  test "the previews render" do
    %w[ default dark delete_only ].each do |scenario|
      render_preview(scenario, from: BulkBarPreview)
      assert_selector "tbody input[type=checkbox]", count: 3
      assert_selector "[role=toolbar]", visible: :all
    end
  end

  private

  def columns
    [
      DataGrid::Column.new(key: "title", label: "Title", icon: "text-aa", cell: "Cell::Text", rule: { kind: "text", column: "title" }, editable: true),
      DataGrid::Column.new(key: "amount", label: "Amount", icon: "number-square-one", cell: "Cell::Number", rule: { kind: "integer", column: "amount" }, editable: true),
      DataGrid::Column.new(key: "done", label: "Done", icon: "toggle-left", cell: "Cell::Boolean", rule: { kind: "boolean", column: "done" }, editable: true),
      DataGrid::Column.new(key: "note", label: "Note", icon: "paperclip", cell: "Cell::File", rule: { kind: "file", column: "note" }, editable: true)
    ]
  end
end
