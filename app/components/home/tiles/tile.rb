# One tile of Home::Tiles. `caption:` a mono line under the title (the identifier); `badge:` a word
# beside it (Current); `facts:` [ { label:, href: } ], numbers that open their lists; `change:`
# { at:, name: } the last change, with the avatar of who made it when known; `summary:` what the
# narrow row says under the title; `status:` { label:, tone: }, a state of the tile (Draft, Publication
# failed) with the facts on a card and before the end of the narrow row; `action:` { label:, href:, name: },
# a small secondary button, below `sm` an icon of 44 px named `name` (the label when nil) in place
# of the arrow.
class Home::Tiles::Tile < Ui::Base
  ROOT = "relative flex min-h-14 items-center gap-3 border-t border-ui-border px-4 py-2.5 first:border-t-0 hover:bg-ui-muted " \
         "sm:flex-col sm:items-stretch sm:gap-3 sm:rounded-ui-lg sm:border sm:bg-ui-surface sm:p-4 sm:first:border-t"
  OPEN = "min-w-0 truncate text-ui-body font-semibold text-ui-text no-underline outline-none after:absolute after:inset-0 after:content-[''] " \
         "focus-visible:after:outline-2 focus-visible:after:-outline-offset-2 focus-visible:after:outline-ui-accent sm:after:rounded-ui-lg"
  FACT = "relative text-ui-cell text-ui-text-2 underline-offset-2 hover:text-ui-text hover:underline #{FOCUS_RING}"

  def initialize(title:, href:, caption: nil, badge: nil, facts: [], change: nil, summary: nil, status: nil, action: nil, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title and an href" if title.blank? || href.blank?

    @title = title
    @href = href
    @caption = caption.presence
    @badge = badge.presence
    @facts = facts
    @change = change
    @summary = summary.presence
    @status = status
    @action = action
  end
end
