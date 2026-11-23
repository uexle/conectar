# The context column (P8): only from `xl` up (`wide: true`: from 1440 px, beside a page that fills the width, as on the homes), as wide as its column in SettingsLayout, with supporting
# text in kicker + 13 px and no cards. The column runs the page's height and its content stays in view
# while the page scrolls, under the 48 px top bar. Nothing essential lives here, and the screen's shortcuts always close it.
# `shortcuts:` [ { keys:, label: } ], under the `shortcuts_title:` kicker; `:declared` lists the palette's and
# the keys the page declared before the rail (ChromeHelper#declared_shortcuts), so the view writes none.
class ContextRail < Ui::Base
  ROOT = "#{AppShell::ASIDE} font-ui"
  WIDE = "hidden w-[260px] shrink-0 font-ui min-[90rem]:block"
  BODY = "sticky top-0 flex max-h-[calc(100dvh-3rem)] flex-col gap-5 overflow-y-auto -mx-1 px-1 py-6"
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

  def initialize(label:, shortcuts: [], shortcuts_title: nil, wide: false, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
    raise ArgumentError, "#{self.class.name}: shortcuts: need a shortcuts_title:" if shortcuts.present? && shortcuts_title.blank?

    @label = label
    @shortcuts = shortcuts
    @shortcuts_title = shortcuts_title
    @wide = wide
  end

  def before_render
    @shortcuts = helpers.declared_shortcuts if @shortcuts == :declared
  end
end
