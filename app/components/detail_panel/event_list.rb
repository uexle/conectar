# Events of a DetailPanel section as lines of one list card: what happened, then when and who, and
# how it ended (the content of each event, a Ui::Status) on the right. Each line opens the event.
class DetailPanel::EventList < ViewComponent::Base
  class Event < ViewComponent::Base
    LINK = "flex flex-col gap-0.5 px-4 py-3 text-ui-body text-ui-text no-underline hover:bg-ui-muted #{Ui::Base::FOCUS_RING}"

    def initialize(href:, title:, meta:)
      @href = href
      @title = title
      @meta = meta
    end

    def call
      tag.li do
        link_to(@href, class: LINK, data: { turbo_frame: "_top" }) do
          safe_join([
            tag.span(@title),
            tag.span(class: "flex items-center justify-between gap-2 text-ui-caption text-ui-text-3") do
              safe_join([ tag.span(@meta, class: "min-w-0 truncate"), content ].compact)
            end
          ])
        end
      end
    end
  end

  renders_many :events, Event

  def render? = events.any?

  def call
    tag.ul(class: "flex flex-col divide-y divide-ui-border overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface font-ui") do
      safe_join(events)
    end
  end
end
