module Ui
  # A bordered block for a real unit of content (settings, a summary). Flat: no shadow.
  class Card < Base
    TAGS = %i[div section article li].freeze
    PADDING = { none: "p-0", sm: "p-3", md: "p-4", lg: "p-4 sm:p-6" }.freeze
    ROOT = "rounded-ui-lg border border-ui-border bg-ui-surface font-ui text-ui-text"

    def initialize(as: :div, padding: :md, **html)
      super(**html)
      @tag = choice!(:as, as, TAGS)
      @padding = choice!(:padding, padding, PADDING.keys)
    end

    def call
      content_tag(@tag, content, **root_attributes(class: [ ROOT, PADDING.fetch(@padding) ]))
    end
  end
end
