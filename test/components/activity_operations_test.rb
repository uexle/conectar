require "test_helper"

class ActivityOperationsTest < ViewComponent::TestCase
  test "sentences follow the recorded order and the locale" do
    render_inline(ActivityOperations.new(event: published([ { "type" => "add_column", "attribute" => "amount", "name" => "Amount" },
      { "type" => "drop_not_null", "attribute" => "code", "name" => "Code" } ])))
    assert_equal [ "Added the column Amount", "Made Code optional" ], page.all("[data-activity-operations] li").map(&:text)

    I18n.with_locale(:"pt-BR") do
      render_inline(ActivityOperations.new(event: published([ { "type" => "create_table", "attributes" => [ "a", "b" ] },
        { "type" => "require_attribute", "attribute" => "title", "name" => "Título", "backfill" => true } ])))
    end
    assert_equal [ "Criou a tabela com 2 campos", "Tornou Título obrigatório, preenchendo os vazios" ], page.all("[data-activity-operations] li").map(&:text)
  end

  test "an older event has no section and an empty list says nothing was applied" do
    assert_not ActivityOperations.new(event: Organizations::AuditEvent.new(action: "model.published", metadata: { "requested_by" => "Ada" })).render?
    assert_not ActivityOperations.new(event: Organizations::AuditEvent.new(action: "model.publication_failed", metadata: { "operations" => [] })).render?
    assert_equal "", render_inline(ActivityOperations.new(event: Organizations::AuditEvent.new(action: "model.published"))).to_html

    render_inline(ActivityOperations.new(event: published([])))
    assert_text "No schema changes were applied."
    I18n.with_locale(:"pt-BR") { render_inline(ActivityOperations.new(event: published([]))) }
    assert_text "Nenhuma alteração de esquema foi aplicada."
  end

  test "an unknown type or a missing key falls back to a generic sentence" do
    render_inline(ActivityOperations.new(event: published([ { "type" => "rename_table" }, { "type" => "add_column" }, { "type" => "create_table" }, "junk" ])))

    assert_equal [ "Applied an operation: Rename table", "Applied an operation: Add column", "Applied an operation: Create table", "Applied an operation: —" ],
      page.all("[data-activity-operations] li").map(&:text)
  end

  test "a missing name uses the identifier and names are escaped" do
    render_inline(ActivityOperations.new(event: published([ { "type" => "add_file", "attribute" => "photo", "name" => nil },
      { "type" => "drop_unique_key", "attributes" => [ "code", "year" ] },
      { "type" => "publish_junction", "model" => "consultas" },
      { "type" => "create_unique_index", "attribute" => "code", "name" => "<b>Code</b>" } ])))

    assert_equal [ "Added the file photo", "Removed the unique key code + year", "Created the table of the relation consultas", "Made <b>Code</b> unique" ],
      page.all("[data-activity-operations] li").map(&:text)
    assert_no_selector "[data-activity-operations] b"
  end

  private
  def published(operations) = Organizations::AuditEvent.new(action: "model.published", metadata: { "requested_by" => "Ada", "operations" => operations })
end
