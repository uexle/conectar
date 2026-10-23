module Ui
  # A count next to a label ("Open 128"): no fill, no border.
  class Badge < Base
    ROOT = "font-ui text-ui-caption text-ui-text-3 tabular-nums"

    def initialize(count:, max: nil, **html)
      super(**html)
      @count = count
      @max = max
    end

    def render? = !@count.nil?

    private

    def text
      return "#{helpers.number_with_delimiter(@max)}+" if @max && @count > @max

      helpers.number_with_delimiter(@count)
    end
  end
end
