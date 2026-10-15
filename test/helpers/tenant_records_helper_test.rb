require "test_helper"

class TenantRecordsHelperTest < ActionView::TestCase
  test "record_display shows Yes and No for booleans" do
    assert_equal "Yes", record_display(Struct.new(:flag).new(true), :flag, rule: { kind: "boolean" })
    assert_equal "No", record_display(Struct.new(:flag).new(false), :flag, rule: { kind: "boolean" })
  end

  test "record_display translates booleans in pt-BR" do
    I18n.with_locale(:"pt-BR") do
      assert_equal "Sim", record_display(Struct.new(:flag).new(true), :flag, rule: { kind: "boolean" })
      assert_equal "Não", record_display(Struct.new(:flag).new(false), :flag, rule: { kind: "boolean" })
    end
  end

  test "record_display localizes dates" do
    date = Date.new(2026, 10, 14)

    assert_equal "2026-10-14", record_display(Struct.new(:due).new(date), :due, rule: { kind: "date" })
    I18n.with_locale(:"pt-BR") do
      assert_equal "14/10/2026", record_display(Struct.new(:due).new(date), :due, rule: { kind: "date" })
    end
  end

  test "record_display formats decimals without scientific notation" do
    value = BigDecimal("1234.5")

    assert_equal "1,234.5", record_display(Struct.new(:amount).new(value), :amount, rule: { kind: "decimal" })
    I18n.with_locale(:"pt-BR") do
      assert_equal "1.234,5", record_display(Struct.new(:amount).new(value), :amount, rule: { kind: "decimal" })
    end
  end

  test "record_display shows zero for numbers and No for false" do
    assert_equal "0", record_display(Struct.new(:amount).new(0), :amount, rule: { kind: "integer" })
    assert_equal "0", record_display(Struct.new(:amount).new(BigDecimal("0")), :amount, rule: { kind: "decimal" })
    assert_equal "No", record_display(Struct.new(:flag).new(false), :flag, rule: { kind: "boolean" })
  end

  test "record_display shows an em dash when empty" do
    assert_equal "—", record_display(Struct.new(:title).new(nil), :title, rule: { kind: "text" })
    assert_equal "—", record_display(Struct.new(:title).new(""), :title, rule: { kind: "text" })
    assert_equal "—", record_display(Struct.new(:flag).new(nil), :flag, rule: { kind: "boolean" })
  end

  test "record_display shows the file name or an em dash" do
    missing = Object.new
    def missing.attached? = false

    present = Struct.new(:filename) do
      def attached? = true
    end.new("photo.png")

    assert_equal "—", record_display(Struct.new(:photo).new(missing), :photo, rule: { kind: "file" })
    assert_equal "photo.png", record_display(Struct.new(:photo).new(present), :photo, rule: { kind: "file" })
  end
end
