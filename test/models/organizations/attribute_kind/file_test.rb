require "test_helper"

class Organizations::AttributeKind::FileTest < ActiveSupport::TestCase
  Row = Struct.new(:photo)

  class Attached < SimpleDelegator
    def attached? = __getobj__.present?
  end

  setup { @kind = Organizations::AttributeKind.fetch("file") }

  test "has no column and is not a scalar" do
    assert_nil @kind.column_type
    assert_not @kind.scalar?
    assert_not @kind.accepts_default?
    assert @kind.file?
  end

  test "serializes the attachment with a signed URL on the caller host" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("pdf"), filename: "doc.pdf", content_type: "application/pdf")
    data = @kind.serialize(Row.new(Attached.new(blob)), { identifier: "photo" }, url_options: { host: "acme.example.test", protocol: "https" })

    assert_equal %w[ filename content_type byte_size url ], data["photo"].keys
    assert_equal [ "doc.pdf", "application/pdf", 3 ], data["photo"].values_at("filename", "content_type", "byte_size")
    assert data["photo"]["url"].start_with?("https://acme.example.test/rails/active_storage/blobs/")
    assert_equal({ "photo" => nil }, @kind.serialize(Row.new(Attached.new(nil)), { identifier: "photo" }))
  end

  test "is empty without an attachment and formats the filename" do
    assert @kind.empty_value?(nil)
    assert @kind.empty_value?(Attached.new(nil))
    assert_not @kind.empty_value?(Attached.new(Struct.new(:filename).new("doc.pdf")))
    assert_equal "doc.pdf", @kind.format(Struct.new(:filename).new("doc.pdf"))
  end
end
