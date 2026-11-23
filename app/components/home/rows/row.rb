# One row of Home::Rows.
class Home::Rows::Row < Ui::Base
  ROOT = "relative flex min-h-14 items-center gap-3 border-t border-ui-border px-4 py-2.5 first:border-t-0 hover:bg-ui-muted sm:min-h-12"
  OPEN = "min-w-0 text-ui-body font-medium text-ui-text no-underline outline-none after:absolute after:inset-0 after:content-[''] " \
         "focus-visible:after:outline-2 focus-visible:after:-outline-offset-2 focus-visible:after:outline-ui-accent"

  def initialize(title:, href:, caption: nil, tone: nil, icon: nil, avatar: nil, at: nil, action: nil, mono: false, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title and an href" if title.blank? || href.blank?

    @title = title
    @href = href
    @caption = caption.presence
    @tone = (choice!(:tone, tone, Ui::Status::TONES.keys) if tone)
    @icon = icon
    @avatar = avatar
    @at = at
    @action = action.presence
    @mono = mono
  end

  private

  def open_classes = [ OPEN, ("font-ui-mono" if @mono) ].compact.join(" ")
end
