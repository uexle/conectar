module Ui
  # Trail of ancestors ending in the current page. The last item is never a link.
  class Breadcrumb < Base
    NAV = "font-ui text-ui-body"
    LIST = "flex flex-wrap items-center gap-x-1.5 gap-y-1"
    LINK = "rounded-ui-sm text-ui-text-3 no-underline transition-colors duration-[120ms] ease-ui hover:text-ui-text #{FOCUS_RING}"

    class Item < ViewComponent::Base
      attr_reader :href

      def initialize(href: nil)
        @href = href.presence
      end

      def call = content
    end

    renders_many :items, Item

    def initialize(label: nil, **html)
      super(**html)
      @label = label
    end

    def render? = items.any?

    private

    def nav_attributes = root_attributes(aria: { label: @label.presence || t("ui.breadcrumb.label") }, class: NAV)

    def last?(item) = item.equal?(items.last)

    # What identifies the crumb across pages, for the page transitions to keep it in place: its label,
    # since the current page has no link and the same crumb links elsewhere once it is an ancestor.
    def crumb_key(item) = item.to_s.strip
  end
end
