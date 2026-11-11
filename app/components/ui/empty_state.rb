module Ui
  # What to show where a list or a page has nothing yet: say what is missing and offer the way out.
  class EmptyState < Base
    LEVELS = [ 1, 2, 3, 4 ].freeze

    renders_one :primary_action, ->(**args) { Ui::Button.new(**args, variant: :default) }
    renders_one :secondary_action, ->(**args) { Ui::Button.new(**args, variant: :secondary) }

    def initialize(title:, description: nil, icon: nil, icon_variant: :duotone, level: 2, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a title" if title.blank?

      @title = title
      @description = description.presence
      @icon = icon
      @icon_variant = icon_variant
      @level = choice!(:level, level, LEVELS)
    end

    def before_render
      raise ArgumentError, "#{self.class.name} has a secondary action but no primary one" if secondary_action? && !primary_action?
    end
  end
end
