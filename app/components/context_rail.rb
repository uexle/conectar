# The context column (P8): 260 px, only from 1440 px up, with supporting text in kicker + 13 px and no
# cards. Nothing essential lives here, and the screen's shortcuts always close it.
# `shortcuts:` [ { keys:, label: } ], under the `shortcuts_title:` kicker.
class ContextRail < Ui::Base
  ROOT = "hidden w-[260px] shrink-0 flex-col gap-5 overflow-y-auto border-l border-ui-border px-5 py-6 font-ui min-[1440px]:flex"
  KICKER = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"

  class Block < ViewComponent::Base
    def initialize(title:)
      @title = title
    end

    def call
      tag.div(class: "flex flex-col gap-1.5") do
        safe_join([ tag.h2(@title, class: KICKER), tag.div(content, class: "text-ui-cell text-ui-text-2") ])
      end
    end
  end

  renders_many :blocks, Block

  def initialize(label:, shortcuts: [], shortcuts_title: nil, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
    raise ArgumentError, "#{self.class.name}: shortcuts: need a shortcuts_title:" if shortcuts.any? && shortcuts_title.blank?

    @label = label
    @shortcuts = shortcuts
    @shortcuts_title = shortcuts_title
  end
end
