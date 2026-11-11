module Ui
  # Initials in a circle. Users have no photo in the model, so there is no image.
  class Avatar < Base
    SIZES = {
      sm: "size-5 text-[10px]",
      md: "size-6 text-[10px]",
      lg: "size-8 text-[13px]",
      panel: "size-10 text-[15px]",
      xl: "size-12 text-[17px]"
    }.freeze
    CIRCLE = "inline-flex shrink-0 items-center justify-center rounded-full bg-ui-muted font-ui font-semibold leading-none text-ui-text-2"

    def initialize(name:, size: :md, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a name" if name.blank?

      @name = name.to_s.strip
      @size = choice!(:size, size, SIZES.keys)
    end

    private

    def initials
      words = @name.split
      [ words.first, words.last ].uniq.map { |word| word[0] }.join.upcase
    end

    def avatar_attributes
      root_attributes(role: "img", aria: { label: @name }, class: [ CIRCLE, SIZES.fetch(@size) ])
    end
  end
end
