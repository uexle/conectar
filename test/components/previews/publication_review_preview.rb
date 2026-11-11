# The builder's publication corner, one scenario per state: a draft, changes, a block, the progress, the
# published table, a failure (open, with the detail), a draft with nothing to publish and someone who can only read.
# Click the pill of the first three to see the popover. The records are built in memory, never saved.
class PublicationReviewPreview < ViewComponent::Preview
  Step = Struct.new(:description)

  def draft = review(status: "draft", operations: [ Step.new("Create the table with 4 fields") ])

  def changes = review(status: "unpublished", operations: [ Step.new("Add the field Notes"), Step.new("Make Code optional"), Step.new("Add a unique key on Code") ])

  def blocked
    review(status: "unpublished", operations: [ Step.new("Make Code required") ], blocks: [ { code: :plan_limit, count: 1, sample: [] } ])
  end

  def publishing = review(status: "publishing")

  def published = review(status: "published")

  def failed = review(status: "error", error: "UNIQUE constraint failed: orders.code")

  def idle_draft = review(status: "draft")

  def read_only = review(status: "unpublished", operations: [ Step.new("Add the field Notes") ], can_publish: false)

  private

  def review(status:, operations: [], blocks: [], error: nil, can_publish: true)
    project = Organizations::Project.new(id: 1, name: "Loja", identifier: "loja00000001")
    model = Organizations::Model.new(id: 1, name: "Orders", identifier: "orders")
    component = PublicationReview.new(status:, model:, project:, operations:, blocks:, error:, can_publish:)
    render_with_template(template: "publication_review_preview/default", locals: { component: })
  end
end
