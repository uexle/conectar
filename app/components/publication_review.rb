# What a table still has to publish, as one element in the corner of the builder: a pill that opens a
# popover with the operations (and the blocks, and the error) and carries Publish in its footer.
# Seven looks, from the table's status and its plan: a draft, changes, blocked and failed are buttons;
# publishing, published and a draft with nothing to publish are plain text with no popover, so the
# corner always says where the table stands. Without `can_publish` the footer is left out.
# model-builder keeps Publish in step with an unsaved inspector (#PUBLISH, #HINT).
class PublicationReview < ViewComponent::Base
  PUBLISH = "model-builder-publish"
  HINT = "#{PUBLISH}-hint"
  ID = "publication-review"

  PILL = "inline-flex h-8 max-w-[calc(100vw-2rem)] items-center rounded-full pr-3 text-ui-cell font-medium whitespace-nowrap " \
         "#{Ui::Base::FOCUS_RING}"
  # The clickable looks: the accent one asks for the publication, the neutral one reports a problem.
  # The soft accent laid over the surface: the same light tone, opaque over the canvas.
  ACCENT = "border border-ui-accent/35 bg-ui-surface bg-linear-to-r from-ui-accent-soft to-ui-accent-soft text-ui-accent-hover shadow-ui-1"
  NEUTRAL = "border border-ui-border bg-ui-surface text-ui-text shadow-ui-1 hover:bg-ui-muted"
  # The states that only report (publishing, published, a draft with nothing to publish): same outline, no shadow.
  PLAIN = "border border-ui-border bg-ui-surface text-ui-text-2"

  # The start of the pill, apart from PILL so no two classes set the same property. The round lead sits
  # concentric with the pill's round end (its centre 16 px from the edge), with 8 px before the text:
  # the 18 px circle of draft and changes, and published's 16 px check.
  LEADS = { draft: "pl-1.5 gap-2", changes: "pl-1.5 gap-2", published: "pl-[7px] gap-2" }.freeze
  LEAD = "pl-3 gap-1.5"

  LOOKS = {
    draft: { style: ACCENT, icon: "pencil-simple", icon_class: "", text: :draft, button: true },
    changes: { style: ACCENT, icon: nil, icon_class: "", text: :changes, button: true },
    blocked: { style: NEUTRAL, icon: "warning", icon_class: "text-ui-danger", text: :blocked, button: true },
    error: { style: NEUTRAL, icon: "x-circle", icon_class: "text-ui-danger", text: :error, button: true },
    publishing: { style: PLAIN, icon: nil, icon_class: "", text: :publishing, button: false },
    published: { style: PLAIN, icon: "check-circle", icon_class: "text-ui-success", text: :published, button: false },
    idle_draft: { style: PLAIN, icon: "pencil-simple", icon_class: "text-ui-text-3", text: :idle_draft, button: false }
  }.freeze

  # Wider than a Popover, with the footer reaching the edges.
  class Panel < Ui::Popover
    PANEL = Ui::Popover::PANEL.sub("w-max max-w-80", "w-[340px] max-w-[calc(100vw-2rem)]")
                            .sub("overflow-auto", "overflow-hidden flex-col [&:popover-open]:flex")
                            .sub(" p-3 ", " p-0 ")
  end

  # status: ModelBuilder.status; operations/blocks: the Publication's, blocks only with operations;
  # base_errors: the model's, error: the failed publication's detail.
  def initialize(status:, model:, project:, operations: [], blocks: [], base_errors: [], error: nil, can_publish: false)
    @status = status
    @model = model
    @project = project
    @operations = operations
    @blocks = blocks
    @base_errors = base_errors
    @error = error
    @can_publish = can_publish
  end

  def state
    @state ||=
      if @status == "publishing" then :publishing
      elsif @status == "error" || (@base_errors.any? && @operations.empty?) then :error
      elsif @blocks.any? then :blocked
      elsif @operations.empty? then @status == "draft" ? :idle_draft : :published
      elsif @status == "draft" then :draft
      else :changes
      end
  end

  private

  def look = LOOKS.fetch(state)

  def button? = look.fetch(:button)

  def count = state == :blocked ? @blocks.size : @operations.size

  # Below sm the pill keeps the icon (or the count) and the caret; the whole name is the aria-label.
  def label = t("publication_review.#{look.fetch(:text)}", count:)

  def open? = @base_errors.any? || state == :error

  def disabled? = @blocks.any?

  def circle? = state.in?(%i[draft changes])

  def pill_classes = [ PILL, look.fetch(:style), LEADS.fetch(state, LEAD) ]

  def note = (t("publication_review.blocked_note") if disabled?)
end
