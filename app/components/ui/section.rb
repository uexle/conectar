module Ui
  # A titled block of a page: title, optional description and actions, then the body.
  class Section < Base
    LEVELS = [ 2, 3, 4 ].freeze

    renders_one :actions

    def initialize(title:, description: nil, level: 2, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a title" if title.blank?

      @title = title
      @description = description.presence
      @level = choice!(:level, level, LEVELS)
      @title_id = "#{@html[:id] || "ui-section-#{SecureRandom.hex(3)}"}-title"
    end

    private

    def section_attributes = root_attributes(aria: { labelledby: @title_id }, class: "flex flex-col gap-4 font-ui")
  end
end
