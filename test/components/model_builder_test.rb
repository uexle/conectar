require "test_helper"

class ModelBuilderTest < ViewComponent::TestCase
  test "lists the fields with their kind, a handle to reorder each and the field open marked" do
    preview("enumeration")

    assert_selector "h2#model-builder-fields", text: /Fields\s+4/
    assert_selector "[data-controller=field-order][data-field-order-url-value='/loja00000001/models/1/attribute_order']"
    assert_selector "ul[aria-label=Fields] li[draggable=true][data-field-order-target=item]", count: 4
    assert_selector "ul[aria-label=Fields] li[data-id='11'] a", text: /Customer\s+Relation Customers/
    assert_selector "ul[aria-label=Fields] a[aria-current=page][href='/loja00000001/models/1?field=12']", text: /Status/
    assert_selector "ul[aria-label=Fields] a[aria-current=page]", count: 1
    assert_selector "button[aria-label='Move Status. Drag, or press Alt+Up or Alt+Down.'][data-action='keydown->field-order#key']"
    assert_selector "p[aria-live=polite][data-field-order-target=status]"
    assert_selector "[data-controller=field-order] + a#add-schema-attribute:last-child"
    assert_selector "a#add-schema-attribute.border-dashed[href='/loja00000001/models/1?field=new'][data-turbo-frame=field_inspector]", text: "Add field"
    assert_no_selector "#model-builder-fields ~ a, h2 + a"
  end

  test "marks only the fields changed after the first publication" do
    preview("enumeration")
    assert_selector "li[data-id='14']", text: /Notes.*Not published yet/m
    assert_no_selector "li[data-id='12']", text: /Not published yet/

    preview("table")
    assert_no_text "Not published yet"
  end

  test "shows the system fields, the owner among them, and the unique keys with a way to add one" do
    preview("table")

    assert_selector "#model-builder-system", text: "System fields"
    %w[ ID Created\ at Updated\ at Owner ].each { |name| assert_selector "#model-builder-system ~ ul li", text: name }
    assert_selector "#unique-keys h2", text: /Unique keys\s+0/
    assert_selector "#unique-keys > a#add-schema-unique-key.border-dashed:last-child[href='/loja00000001/models/1?key=new']"
    assert_selector "#unique-keys p", text: /Records cannot repeat/
  end

  test "where the publication stands is one element over the canvas, and the inspector sits in its frame" do
    preview("table")

    assert_selector "div.absolute.top-3.right-4 > [data-controller=ui--popover]#publication-review", count: 1
    assert_selector "div.absolute.top-3.right-4 > *", count: 1
    assert_no_selector "#model-builder-status, #pending-changes"
    assert_selector "button#publication-review-toggle[popovertarget=publication-review-panel][aria-expanded=false]", text: "Publish draft"
    assert_selector "#publication-review-panel[popover=auto][role=dialog] li", text: "Create the table", visible: :all
    assert_selector "turbo-frame#field_inspector[data-model-builder-target=frame] section[data-mode=table]"
    assert_selector "template[data-model-builder-target=skeleton]", visible: :all
    skeleton = template("model-builder")
    assert skeleton.at_css("section[aria-busy=true] header button[data-action='model-builder#close']")
    assert_equal 4, skeleton.at_css("section > div[aria-hidden]").element_children.size, "the title and three fields"
    assert_selector "template[data-model-builder-target=error]", visible: :all
  end

  test "Publish is in the popover's footer, the hint ready for an unsaved inspector" do
    preview("table")

    assert_selector "#publication-review-panel form[action$='/publication'][data-turbo-frame=_top] button#model-builder-publish:not([disabled])[aria-describedby~=model-builder-publish-hint]", text: "Publish", visible: :all
    assert_selector "#publication-review-panel p#model-builder-publish-hint[hidden]", text: "Save the field before publishing", visible: :all
  end

  test "who cannot update sees the changes without Publish; a publication or a junction draft has none to offer" do
    preview("read_only")
    assert_selector "#publication-review-toggle[data-state=changes]"
    assert_no_selector "#model-builder-publish", visible: :all

    preview("publishing")
    assert_selector "#publication-review[data-state=publishing]", text: "Publishing"
    assert_no_selector "#model-builder-publish", visible: :all

    render_inline(builder(stub_model(published: true, pending: false)))
    assert_selector "#publication-review[data-state=published]", text: "Published"
    assert_no_selector "button#publication-review-toggle"

    render_inline(builder(stub_model(junction: true)))
    assert_selector "#publication-review[data-state=idle_draft]", text: "Draft"
    assert_no_selector "#model-builder-publish", visible: :all
  end

  test "a refused publication opens the panel with the error on top" do
    preview("refused")

    assert_selector "#publication-review[data-ui--popover-open-value=true]"
    assert_selector "#publication-review-panel[popover=manual] [role=alert]", text: "Add a field before publishing.", visible: :all
  end

  test "a publication under way shows its progress, without polling the page" do
    preview("publishing")

    assert_selector "#publication-review[role=status][aria-busy=true]", text: "Publishing"
    assert_no_selector "[data-controller~=publication-status]"
    assert_selector "[data-controller=model-builder][data-action*='turbo:before-stream-render@document->model-builder#hold']"
  end

  test "a failed publication opens the panel with the reason" do
    preview("failed")

    assert_selector "#publication-review[data-ui--popover-open-value=true]"
    assert_selector "#publication-review-panel [role=alert][data-state=failed]", text: /Publishing failed\.\s+UNIQUE constraint failed: orders\.code/, visible: :all
  end

  test "a relation's kind has the table after the type and N:N apart, in accent" do
    model = ModelBuilderPreview.new.send(:orders)
    model.model_attributes.first.cardinality = "n_to_n"
    render_inline(ModelBuilder.new(model:, project: Organizations::Project.new(identifier: "loja00000001"), inspector: { mode: :missing }, related_models: [], can_update: true, can_delete: true))

    assert_selector "li[data-id='11'] a > span.truncate", text: "Relation Customers N:N"
    assert_selector "li[data-id='11'] span.text-ui-accent", text: "N:N"
    assert_no_text "·"
  end

  test "the project diagram sits between the fields and the inspector from xl, the open table and field marked" do
    preview("enumeration")

    assert_selector "div.max-xl\\:hidden > section#schema-canvas[data-schema-canvas-selected-value='1']"
    assert_selector "#schema-canvas li[aria-current=page][data-id='1']", text: /Orders.*Customer.*→ Customers.*Status.*Enumeration/m
    assert_selector "#schema-canvas li[data-id='1'] a[aria-current=page][href='/loja00000001/models/1?field=12'][data-turbo-frame=field_inspector][data-model-builder-target=link]", text: /Status/
    assert_selector "#schema-canvas li[data-id='2'] a[href='/loja00000001/models/2']:not([data-turbo-frame])", text: "Customers"
    assert_selector "#schema-canvas g[data-from='1'][data-row='0'][data-to='2']"
  end

  test "an empty model invites the first field" do
    preview("empty")

    assert_selector "h2#model-builder-fields", text: /Fields\s+0/
    assert_text "No fields yet"
    assert_no_selector "[data-controller=field-order]"
  end

  test "who cannot update the schema gets no handle, no reorder, no add and no pending list" do
    preview("read_only")

    assert_selector "ul[aria-label=Fields] li", count: 4
    assert_no_selector "li[draggable]"
    assert_no_selector "[data-controller=field-order]"
    assert_no_selector "button[aria-label^=Move]"
    assert_no_link "Add field"
    assert_no_selector "#add-schema-unique-key"
    assert_no_selector "#model-builder-publish", visible: :all
  end

  test "status follows the publication" do
    model = Organizations::Model.new(publication_status: "published", published_at: Time.current)
    model.define_singleton_method(:unpublished_changes?) { true }
    assert_equal "unpublished", ModelBuilder.status(model)

    model.define_singleton_method(:unpublished_changes?) { false }
    assert_equal "published", ModelBuilder.status(model)
    assert_equal "draft", ModelBuilder.status(Organizations::Model.new(publication_status: "draft"))
    assert_equal "publishing", ModelBuilder.status(Organizations::Model.new(publication_status: "publishing"))
    assert_equal "error", ModelBuilder.status(Organizations::Model.new(publication_status: "error", published_at: Time.current))
  end

  test "each enumeration color has the dot of its grid cell, each its own" do
    assert_equal "bg-ui-warning", ModelBuilder.dot_class("warning")
    assert_equal "bg-ui-accent", ModelBuilder.dot_class("primary")
    assert_equal "bg-ui-accent/40", ModelBuilder.dot_class("info")
    assert_equal "bg-ui-text", ModelBuilder.dot_class("neutral")
    assert_equal ModelBuilder.dot_classes.values.uniq, ModelBuilder.dot_classes.values
    assert_equal "bg-ui-text-3", ModelBuilder.dot_class("ghost")
    assert_equal "bg-ui-text-3", ModelBuilder.dot_class("unknown")
  end

  test "the previews render" do
    %w[ table enumeration new_relation error read_only refused publishing failed missing empty dark ].each do |scenario|
      preview(scenario)
      assert_selector "turbo-frame#field_inspector section[aria-labelledby=field-inspector-title]"
    end
  end

  private

  def builder(model)
    ModelBuilder.new(model:, project: Organizations::Project.new(identifier: "loja00000001"), inspector: { mode: :missing }, related_models: [], can_update: true, can_delete: true)
  end

  def stub_model(published: false, pending: true, junction: false)
    model = Organizations::Model.new(id: 1, name: "Orders", identifier: "orders", junction:, published_at: (Time.current if published),
                                     publication_status: published ? "published" : "draft")
    model.define_singleton_method(:unpublished_changes?) { pending }
    model
  end

  # render_preview keeps the page of the previous render; this one starts afresh.
  def preview(name)
    render_preview(name, from: ModelBuilderPreview)
    @page = nil
  end
end
