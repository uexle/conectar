require "test_helper"

class PublicationReviewTest < ViewComponent::TestCase
  test "a draft is a button that opens what the creation does, with Publish in the footer" do
    preview("draft")

    assert_selector "button#publication-review-toggle[aria-haspopup=dialog][aria-expanded=false][data-state=draft][aria-label='Publish draft']", text: "Publish draft"
    assert_selector "#publication-review-toggle svg", count: 2
    assert_selector "#publication-review-toggle.rounded-full.h-8.bg-ui-surface.from-ui-accent-soft.text-ui-accent-hover"
    assert_selector "#publication-review-panel[popover=auto][role=dialog]", text: "Create the table with 4 fields", visible: :all
    assert_selector "#publication-review-panel .h-12.border-t form[action$='/publication'][data-turbo-frame=_top] button#model-builder-publish:not([disabled]).bg-ui-accent", text: "Publish", visible: :all
    assert_selector "#publication-review-panel p#model-builder-publish-hint[hidden]", text: "Save the field before publishing", visible: :all
  end

  test "changes count the operations and list them" do
    preview("changes")

    assert_selector "#publication-review-toggle[data-state=changes]", text: "Publish changes"
    assert_selector "#publication-review-toggle span.rounded-full.bg-ui-accent.text-ui-on-accent", text: "3"
    assert_selector "#publication-review-panel p.font-medium", text: "3 changes to publish", visible: :all
    assert_selector "#publication-review-panel li", count: 3, visible: :all
    assert_selector "#publication-review-panel button#model-builder-publish:not([disabled])", visible: :all
  end

  test "blocks come first, Publish is disabled and the footer gives the reason" do
    preview("blocked")

    assert_selector "#publication-review-toggle[data-state=blocked][aria-label='1 blocker'].bg-ui-surface", text: "1 blocker"
    assert_selector "#publication-review-toggle svg.text-ui-danger"
    assert_selector "#publication-review-panel", text: /1 blocker.*plan limit.*1 change to publish.*Make Code required/mi, visible: :all
    assert_selector "#publication-review-panel button#model-builder-publish[disabled][data-blocked][aria-describedby~=model-builder-publish-reason]", visible: :all
    assert_selector "#publication-review-panel p#model-builder-publish-reason", text: "Fix the blockers to publish.", visible: :all
  end

  test "publishing is not a button: a spinner and the word" do
    preview("publishing")

    assert_selector "span#publication-review[role=status][aria-busy=true][data-state=publishing]", text: "Publishing…"
    assert_selector "span.motion-safe\\:animate-spin"
    assert_no_selector "button"
    assert_no_selector "[aria-haspopup]"
  end

  test "published reports with a check in an outlined pill: no button, no popover, no shadow" do
    preview("published")

    assert_selector "span#publication-review[data-state=published].border.bg-ui-surface:not(.shadow-ui-1)", text: "Published"
    assert_selector "svg.text-ui-success"
    assert_no_selector "button"
    assert_no_selector "[aria-haspopup]"
    assert_no_selector "[popover]", visible: :all
  end

  test "a failure opens by itself with the detail and lets you publish again" do
    preview("failed")

    assert_selector "[data-controller=ui--popover][data-ui--popover-open-value=true]#publication-review"
    assert_selector "#publication-review-toggle[data-state=error]", text: "Publishing failed"
    assert_selector "#publication-review-toggle svg.text-ui-danger"
    assert_selector "#publication-review-panel[popover=manual] [role=alert][data-state=failed]", text: /Publishing failed\.\s+UNIQUE constraint failed: orders\.code/, visible: :all
    assert_selector "#publication-review-panel button#model-builder-publish:not([disabled])", visible: :all
  end

  test "a draft with nothing to publish is plain text" do
    preview("idle_draft")

    assert_selector "span#publication-review[data-state=idle_draft]", text: "Draft"
    assert_no_selector "button"
  end

  test "who cannot update sees the changes without Publish" do
    preview("read_only")

    assert_selector "#publication-review-toggle[data-state=changes]"
    assert_selector "#publication-review-panel", text: "Add the field Notes", visible: :all
    assert_no_selector "#model-builder-publish", visible: :all
    assert_no_selector "form", visible: :all
  end

  test "base errors sit on top of the panel, in danger, and open it" do
    model = Organizations::Model.new(id: 1, name: "Orders", identifier: "orders")
    render_inline(PublicationReview.new(status: "draft", model:, project: Organizations::Project.new(identifier: "loja00000001"), base_errors: [ "Add a field before publishing." ],
                                        operations: [ PublicationReviewPreview::Step.new("Create the table") ], can_publish: true))

    assert_selector "#publication-review[data-ui--popover-open-value=true]"
    assert_selector "#publication-review-panel > div > div [role=alert].text-ui-danger", text: "Add a field before publishing.", visible: :all
  end

  private

  def preview(name)
    render_preview(name, from: PublicationReviewPreview)
    @page = nil
  end
end
