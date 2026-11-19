require "test_helper"

class TenantProjectHomeHelperTest < ActionView::TestCase
  Item = Organizations::Attention::Item
  Project = Struct.new(:identifier) { def to_param = identifier }
  Model = Struct.new(:id, :name, :identifier, :publication_status, :publication_error, :updated_at) do
    def to_param = id.to_s
    def publication_error? = publication_status == "error"
    def publication_published? = publication_status == "published"
  end

  setup { @project = Project.new("k3f9x2m1q8zt") }

  test "the drafts of attention open Structure, a failed publication its model with the message" do
    broken = Model.new(1, "Suppliers", "suppliers", "error", "CNPJ repeats", 2.hours.ago)
    rows = project_home_attention_rows(@project, [
      Item.new(kind: :publication, tone: :danger, count: 1, subject: broken, at: broken.updated_at),
      Item.new(kind: :drafts, tone: :neutral, count: 2, subject: Model.new(2, "Returns", "returns", "draft", nil, 1.day.ago), at: 1.day.ago)
    ])

    assert_equal tenant_model_path(@project, broken), rows.first[:href]
    assert_match(/CNPJ repeats/, rows.first[:caption])
    assert_equal tenant_models_path(@project), rows.second[:href]
    assert_equal I18n.t("tenant.project_homes.attention.drafts.title", count: 2), rows.second[:title]
    assert_equal %i[ danger neutral ], rows.pluck(:tone)
  end

  test "publication speaks of the failure with its message, or of the request running" do
    failed = project_home_publication(Model.new(1, "Suppliers", "suppliers", "error", "CNPJ repeats", 2.hours.ago))
    running = project_home_publication(Model.new(1, "Suppliers", "suppliers", "publishing", nil, 1.minute.ago))

    assert_equal :danger, failed[:tone]
    assert_match(/CNPJ repeats/, failed[:text])
    assert_equal :accent, running[:tone]
    assert_equal I18n.t("tenant.project_homes.publication.publishing.title", model: "Suppliers"), running[:title]
  end

  test "a table tile has New with create and the state of its publication only for schema" do
    model = Model.new(1, "Notes", "notes", "error", "x", 1.hour.ago)
    tile = project_home_table_tile(@project, model, stats: { count: 1200, at: 1.hour.ago }, change: nil, create: true, schema: true)

    assert_equal "1,200 records", tile[:summary]
    assert_equal new_tenant_record_path(@project, "notes"), tile[:action][:href]
    assert_equal "New record in Notes", tile[:action][:name]
    assert_equal :danger, tile[:status][:tone]
    assert_nil project_home_table_tile(@project, model, stats: { count: 0, at: nil }, change: nil, create: false, schema: false).values_at(:status, :action, :change).compact.first
  end

  test "continue names the entries inside the project" do
    rows = project_home_recent_rows([ { kind: :table, label: "Notes", caption: "Table in Acme", path: "/x", icon: "table" },
                                      { kind: :record, label: "PED-1", caption: "Record in Notes", path: "/y", icon: "rows" } ])

    assert_equal [ "Table", "Record in Notes" ], rows.pluck(:caption)
  end
end
