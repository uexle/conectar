module Ui
  # Numbered pages with previous/next. The caller supplies `url`, a callable that maps a page
  # number to a path. The window of numbers is the same as Formable::Page#page_numbers.
  class Pagination < Base
    NAV = "font-ui"
    LIST = "flex items-center gap-1"
    NUMBER = "h-7 min-w-7 items-center justify-center rounded-ui-md px-1.5 text-ui-cell tabular-nums no-underline " \
             "transition-colors duration-[120ms] ease-ui #{FOCUS_RING}"
    IDLE = "hidden text-ui-text-2 hover:bg-ui-muted sm:inline-flex"
    CURRENT = "inline-flex bg-ui-muted font-medium text-ui-text"
    GAP = "hidden px-1 text-ui-cell text-ui-text-3 sm:inline"

    def initialize(page:, pages:, url:, label: nil, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} page: #{page.inspect} is outside 1..#{pages}" if pages.positive? && !(1..pages).cover?(page)

      @page = page
      @pages = pages
      @url = url
      @label = label
    end

    def render? = @pages > 1

    private

    def nav_attributes = root_attributes(aria: { label: @label.presence || t("ui.pagination.label") }, class: NAV)

    # Page numbers with nil standing for a jump ("…").
    def entries
      numbers = if @pages <= 7
        (1..@pages).to_a
      else
        [ 1, *((@page - 2)..(@page + 2)).select { |number| number.between?(1, @pages) }, @pages ].uniq.sort
      end
      numbers.each_with_object([]) do |number, list|
        list << nil if list.any? && list.last && number > list.last + 1
        list << number
      end
    end

    def number_link(number)
      link_to number, @url.call(number), class: [ NUMBER, IDLE ], aria: { label: t("ui.pagination.page", number: number) }
    end
  end
end
