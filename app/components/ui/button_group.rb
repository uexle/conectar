module Ui
  class ButtonGroup < Base
    # Buttons side by side: hairline between them, radius only at the ends.
    GROUP = "inline-flex " \
            "[&>a,&>button]:rounded-none [&>a:not(:first-child),&>button:not(:first-child)]:-ml-px " \
            "[&>a:first-child,&>button:first-child]:rounded-l-ui-md [&>a:last-child,&>button:last-child]:rounded-r-ui-md " \
            "[&>a:focus-visible,&>button:focus-visible]:relative [&>a:focus-visible,&>button:focus-visible]:z-10"

    renders_many :items, types: {
      button: { renders: ->(**args) { Ui::Button.new(**grouped(args)) }, as: :button },
      icon_button: { renders: ->(**args) { Ui::IconButton.new(**grouped(args)) }, as: :icon_button }
    }

    def initialize(label:, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @label = label
    end

    def render? = items.any?

    private

    def grouped(args)
      raise ArgumentError, "items of #{self.class.name} are always secondary; variant: is not accepted" if args.key?(:variant)

      args.merge(variant: :secondary)
    end

    def group_attributes
      root_attributes(role: "group", aria: { label: @label }, class: GROUP)
    end
  end
end
