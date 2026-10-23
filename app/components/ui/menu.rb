module Ui
  # A list of actions behind a trigger: a Popover whose panel is a role="menu". Items are buttons
  # (they carry `data:` for Stimulus) or links; ui--menu moves the focus with the arrow keys.
  class Menu < Popover
    PANEL = "mx-0 my-1 inset-auto max-w-80 max-h-[60vh] overflow-auto rounded-ui-lg border border-ui-border bg-ui-surface " \
            "p-1 font-ui text-ui-body text-ui-text shadow-ui-1 #{FADE}"

    renders_many :entries, types: {
      item: { renders: Item, as: :item },
      separator: { renders: -> { tag.div(role: "separator", class: "-mx-1 my-1 h-px bg-ui-border") }, as: :separator }
    }

    private

    def body? = entries.any?

    def min_width = @match_width ? MATCH_WIDTH : "min-w-48"

    def haspopup = "menu"

    def panel_body = safe_join(entries)

    def controllers = "ui--popover ui--menu"

    def wrapper_attributes
      attributes = super
      attributes[:data] = attributes[:data].merge("ui--menu-open-value": (true if @open), action: "keydown->ui--menu#trigger").compact
      attributes
    end

    def panel_attributes
      super.merge(role: "menu").tap do |attributes|
        attributes[:data] = attributes[:data].merge("ui--menu-target": "panel", action: "toggle->ui--popover#sync toggle->ui--menu#opened keydown->ui--menu#keydown click->ui--menu#choose")
      end
    end
  end
end
