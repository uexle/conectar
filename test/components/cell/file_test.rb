require "test_helper"

class Cell::FileTest < ViewComponent::TestCase
  Attachment = Struct.new(:filename, :attached) do
    def attached? = attached
  end

  test "an attached file shows its name and a missing one nothing" do
    column = DataGrid::Column.new(key: "photo", label: "Photo", icon: "paperclip", cell: "Cell::File", rule: { kind: "file", column: "photo", identifier: "photo" })

    render_inline(Cell::File.new(record: Struct.new(:photo).new(Attachment.new("nf-1042.pdf", true)), column:))
    assert_selector "span[title='nf-1042.pdf']", text: "nf-1042.pdf"
    assert_equal "", render_inline(Cell::File.new(record: Struct.new(:photo).new(Attachment.new("", false)), column:)).to_html
  end
end
