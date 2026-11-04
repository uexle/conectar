module Ui
  # Placeholder blocks in the shape of the content that is coming.
  class Skeleton < Base
    SHAPES = %i[lines block].freeze
    HEIGHTS = { sm: "h-16", md: "h-32", lg: "h-48" }.freeze
    LINE_WIDTHS = %w[w-[70%] w-[90%] w-1/2].freeze
    LINE_COUNT = (1..8).freeze
    BLOCK = "rounded-ui-sm bg-ui-muted motion-safe:animate-pulse"

    def initialize(shape: :lines, lines: 3, height: :md, **html)
      super(**html)
      @shape = choice!(:shape, shape, SHAPES)
      @lines = choice!(:lines, lines, LINE_COUNT.to_a)
      @height = choice!(:height, height, HEIGHTS.keys)
    end

    private

    def line_classes(index) = "#{BLOCK} h-3 #{LINE_WIDTHS[index % LINE_WIDTHS.size]}"

    def block_classes = "#{BLOCK} w-full #{HEIGHTS.fetch(@height)}"
  end
end
