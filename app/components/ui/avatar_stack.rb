module Ui
  # Overlapping avatars; beyond `max` the rest collapse into a "+N" circle.
  class AvatarStack < Base
    ROOT = "inline-flex items-center [&>*]:ring-2 [&>*]:ring-ui-bg [&>*:not(:first-child)]:-ml-1.5"

    renders_many :avatars, ->(**args) {
      raise ArgumentError, "avatars of #{self.class.name} take their size from the stack; size: is not accepted" if args.key?(:size)

      Ui::Avatar.new(size: @size, **args)
    }

    def initialize(label:, size: :md, max: 3, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @label = label
      @size = choice!(:size, size, Ui::Avatar::SIZES.keys)
      @max = max
    end

    def render? = avatars.any?

    private

    def shown = avatars.first(@max)

    def hidden_count = avatars.size - @max

    def more_classes = "#{Ui::Avatar::CIRCLE} #{Ui::Avatar::SIZES.fetch(@size)}"

    def stack_attributes
      root_attributes(role: "group", aria: { label: @label }, class: ROOT)
    end
  end
end
