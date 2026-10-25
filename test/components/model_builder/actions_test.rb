require "test_helper"

class ModelBuilder::ActionsTest < ViewComponent::TestCase
  PROJECT = Organizations::Project.new(identifier: "loja00000001")

  test "on the builder: the switch to the records, the status and Publish while there is something to publish" do
    render_inline(actions(model(published: true, pending: true), data_path: "/loja00000001/orders"))

    assert_selector "nav[aria-label='Data or structure'] a[href='/loja00000001/orders']", text: "Data"
    assert_selector "nav a[aria-current=page][href='/loja00000001/models/1']", text: "Structure"
    assert_selector "#model-builder-status", text: "Unpublished changes"
    assert_selector "form[action='/loja00000001/models/1/publication'][data-turbo-frame=_top] button#model-builder-publish:not([disabled])", text: "Publish"
    assert_selector "p#model-builder-publish-hint[hidden]", text: "Save or discard the field before publishing.", visible: :all
  end

  test "nothing to publish, no permission, publishing or a junction draft: no Publish" do
    render_inline(actions(model(published: true, pending: false)))
    assert_selector "#model-builder-status", text: "Published"
    assert_no_selector "#model-builder-publish"

    render_inline(actions(model(published: true, pending: true), can_update: false))
    assert_no_selector "#model-builder-publish"

    render_inline(actions(model(status: "publishing")))
    assert_selector "#model-builder-status", text: "Publishing"
    assert_no_selector "#model-builder-publish"

    render_inline(actions(model(junction: true)))
    assert_no_selector "#model-builder-publish"
  end

  test "without the records' path there is no switch; on the records only the switch" do
    render_inline(actions(model(published: true, pending: false)))
    assert_no_selector "nav"

    render_inline(ModelBuilder::Actions.new(model: model(published: true, pending: true), project: PROJECT, current: :data, data_path: "/loja00000001/orders"))
    assert_selector "nav a[aria-current=page][href='/loja00000001/orders']", text: "Data"
    assert_no_selector "#model-builder-status"
    assert_no_selector "#model-builder-publish"
  end

  private

  def actions(model, data_path: nil, can_update: true)
    ModelBuilder::Actions.new(model:, project: PROJECT, current: :structure, data_path:, can_update:)
  end

  def model(published: false, pending: true, status: nil, junction: false)
    model = Organizations::Model.new(id: 1, name: "Orders", identifier: "orders", junction:, published_at: (Time.current if published),
                                     publication_status: status || (published ? "published" : "draft"))
    model.define_singleton_method(:unpublished_changes?) { pending && !publication_publishing? }
    model
  end
end
