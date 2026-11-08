module Ui
  # Term/value pairs. A missing value shows a dash, and a screen reader hears that it is empty.
  # `:columns` puts up to three short pairs side by side. `:inline` is the line of a side panel: 44 px,
  # the term in 128 px, a hairline between lines (the same measure as DetailPanel::Fact).
  class DescriptionList < Base
    LAYOUTS = %i[stacked inline columns].freeze
    LIST = { stacked: "flex flex-col gap-3", inline: "divide-y divide-ui-border", columns: "grid grid-cols-3 gap-4" }.freeze

    # One pair. The row is a <div>, which HTML allows inside <dl> to group a <dt> with its <dd>.
    class Item < Base
      ROW = { stacked: "flex flex-col gap-0.5", inline: "grid min-h-11 content-center gap-0.5 py-2 sm:grid-cols-[8rem_1fr] sm:gap-x-3", columns: "flex min-w-0 flex-col gap-0.5" }.freeze
      TERM = { stacked: "text-ui-caption", inline: "text-ui-cell", columns: "text-ui-caption" }.freeze

      def initialize(term:, layout:, mono: false, **html)
        super(**html)
        raise ArgumentError, "#{self.class.name} needs a term" if term.blank?

        @term = term
        @layout = layout
        @mono = mono
      end

      def call
        tag.div(**root_attributes(class: ROW.fetch(@layout))) do
          safe_join([ tag.dt(@term, class: "#{TERM.fetch(@layout)} text-ui-text-2"), tag.dd(value, class: value_classes) ])
        end
      end

      private

      def value
        return content if content.present?

        safe_join([ tag.span("—", aria: { hidden: true }, class: "text-ui-text-3"), tag.span(t("ui.description_list.empty"), class: "sr-only") ])
      end

      def value_classes = "min-w-0 break-words #{@mono ? "font-ui-mono text-ui-cell" : "text-ui-body"} text-ui-text"
    end

    renders_many :items, ->(**args) { Item.new(layout: @layout, **args) }

    def initialize(layout: :stacked, **html)
      super(**html)
      @layout = choice!(:layout, layout, LAYOUTS)
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs at least one item" if items.empty?
    end

    def call
      tag.dl(safe_join(items), **root_attributes(class: [ "font-ui", LIST.fetch(@layout) ]))
    end
  end
end
