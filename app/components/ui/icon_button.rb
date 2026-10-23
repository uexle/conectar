module Ui
  # A Button with only an icon: square, and `label:` becomes the accessible name.
  class IconButton < Button
    SQUARES = { sm: "size-7", md: "size-8", lg: "size-10" }.freeze

    def initialize(icon:, label:, variant: :ghost, **rest)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      rest[:aria] = (rest[:aria] || {}).merge(label: label)
      super(icon: icon, variant: variant, **rest)
    end

    private

    def icon_only? = true

    def size_classes = "#{SQUARES.fetch(@size)} p-0"
  end
end
