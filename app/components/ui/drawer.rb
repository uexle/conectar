module Ui
  # A Dialog docked to the right edge, full height. Same slots, same controller; only the shape and
  # the way it comes in differ.
  class Drawer < Dialog
    DIALOG = "#{SURFACE} m-0 ml-auto h-dvh max-h-none w-full max-w-full rounded-l-ui-xl rounded-r-none border-r-0 sm:w-[480px] " \
             "translate-x-full open:translate-x-0 open:starting:translate-x-full motion-reduce:translate-x-0 motion-reduce:open:starting:translate-x-0"
    INNER = "flex h-full min-h-0 flex-col"

    def initialize(title:, dismissible: true, open: false, **html)
      raise ArgumentError, "#{self.class.name} has no size:" if html.key?(:size)

      super(title:, dismissible:, open:, **html)
    end

    private

    def size_classes = nil
  end
end
