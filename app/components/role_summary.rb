# The role editor's summary in sentences (the matrix's callout): what the boxes allow, read as one
# paragraph, inside the `role_summary` frame the editor reloads while the boxes change
# (`/roles/:id/summary`). `saved:` is the summary of the saved role: a sentence it does not have is new
# and stands out. `outside`/`saved_outside`: the projects each one says nothing about.
class RoleSummary < ViewComponent::Base
  FRAME = "role_summary"
  NEW = "bg-transparent font-medium text-ui-accent"

  Part = Data.define(:text, :new)

  def initialize(summary:, saved: summary, outside: [], saved_outside: outside)
    @summary = summary
    @saved = saved
    @outside = outside
    @saved_outside = saved_outside
  end

  def call
    helpers.turbo_frame_tag(FRAME, data: { permission_matrix_target: "summary" }) do
      safe_join(parts.map { |part| part.new ? tag.mark(part.text, class: NEW) : part.text }, " ")
    end
  end

  private

  def parts
    list = @summary.blocks.flat_map do |block|
      known = saved_sentences.fetch(block.reach, [])
      block.sentences.each_with_index.map do |sentence, index|
        text = finished(sentence)
        text = t("permission_matrix.summary.in", reach: block.label, sentences: text) if index.zero? && block.reach != "*"
        Part.new(text:, new: known.exclude?(sentence))
      end
    end
    list << Part.new(text: t("permission_matrix.summary.outside", projects: @outside.to_sentence), new: @outside.sort != @saved_outside.sort) if @outside.any?
    list.presence || [ Part.new(text: t("permission_matrix.summary.empty"), new: false) ]
  end

  def saved_sentences = @saved_sentences ||= @saved.blocks.to_h { |block| [ block.reach, block.sentences ] }

  def finished(sentence) = sentence.match?(/[.!?]\z/) ? sentence : "#{sentence}."
end
