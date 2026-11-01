# The risky action of a DetailPanel, last and apart: the button (the content) and one line that says
# what it does, or why it is off (the note is optional: a delete that goes to the trash needs none).
class DetailPanel::DangerZone < ViewComponent::Base
  def initialize(note: nil)
    @note = note
  end

  def call
    tag.div(class: "flex flex-wrap items-center gap-3 border-t border-ui-border pt-4 font-ui") do
      safe_join([ content, (tag.p(@note, class: "text-ui-caption text-ui-text-2") if @note.present?) ].compact)
    end
  end
end
