module Ui
  # Previous, up to three page numbers and next, on every screen. The numbers are the current page with a neighbour on each side: the
  # first three on the first page, the last three on the last. The caller supplies `url`, a callable that maps a page number to a path.
  class Pagination < Base
    NAV = "font-ui"
    LIST = "flex items-center gap-1"
    NUMBER = "h-7 min-w-7 items-center justify-center rounded-ui-md px-1.5 text-ui-cell tabular-nums no-underline " \
             "transition-colors duration-[120ms] ease-ui #{FOCUS_RING}"
    IDLE = "inline-flex text-ui-text-2 hover:bg-ui-muted"
    CURRENT = "inline-flex bg-ui-muted font-medium text-ui-text"
    SHOWN = 3

    def initialize(page:, pages:, url:, label: nil, link_data: {}, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} page: #{page.inspect} is outside 1..#{pages}" if pages.positive? && !(1..pages).cover?(page)

      @page = page
      @pages = pages
      @url = url
      @label = label
      @link_data = link_data
    end

    def render? = @pages > 1

    private

    def nav_attributes = root_attributes(aria: { label: @label.presence || t("ui.pagination.label") }, class: NAV)

    def numbers
      first = (@page - 1).clamp(1, [ @pages - SHOWN + 1, 1 ].max)
      (first...(first + SHOWN)).select { |number| number <= @pages }
    end

    def number_link(number)
      link_to number, @url.call(number), class: [ NUMBER, IDLE ], aria: { label: t("ui.pagination.page", number: number) }, data: @link_data
    end
  end
end
