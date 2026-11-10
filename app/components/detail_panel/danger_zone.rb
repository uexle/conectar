# The risky action of a DetailPanel, the last block: a hairline above and one row per action, the
# button (the content, icon and label) on the left and the note on the right, in its own column even
# at 375 px. Blocked, the button is disabled and the reason takes the note's place. Archive, when it
# exists, goes before Delete in its own row.
class DetailPanel::DangerZone < ViewComponent::Base
  def initialize(note: nil)
    @note = note
  end

  def call
    tag.div(class: "grid grid-cols-[auto_1fr] items-center gap-3 border-t border-ui-border pt-4 font-ui") do
      safe_join([ content, (tag.p(@note, class: "min-w-0 text-ui-caption text-ui-text-2") if @note.present?) ].compact)
    end
  end
end
