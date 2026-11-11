module Ui
  # A Dialog docked to the right edge (or the left, `side: :left`), full height. Same slots, same
  # controller; only the shape and the way it comes in differ.
  class Drawer < Dialog
    DIALOG = "#{SURFACE} m-0 h-dvh max-h-none w-full max-w-full rounded-none sm:w-[480px] " \
             "open:translate-x-0 motion-reduce:translate-x-0 motion-reduce:open:starting:translate-x-0"
    SIDES = {
      right: "ml-auto rounded-l-ui-xl border-r-0 translate-x-full open:starting:translate-x-full",
      left: "mr-auto rounded-r-ui-xl border-l-0 -translate-x-full open:starting:-translate-x-full"
    }.freeze
    INNER = "flex h-full min-h-0 flex-col"

    def initialize(title:, side: :right, dismissible: true, open: false, **html)
      raise ArgumentError, "#{self.class.name} has no size:" if html.key?(:size)

      super(title:, dismissible:, open:, **html)
      @side = choice!(:side, side, SIDES.keys)
    end

    private

    def size_classes = nil

    def dialog_classes = [ self.class::DIALOG, SIDES.fetch(@side) ]

    # page_transitions.js closes an open drawer that starts a visit before the next page renders.
    def dialog_attributes = super.deep_merge(data: { drawer: "" })
  end
end
