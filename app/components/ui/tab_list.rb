module Ui
  # Real tabs (`role="tablist"`): buttons that switch what the page shows, without a URL. One tab in
  # the Tab order; ← → Home End move and select (ui--tab-list). Every tab controls `controls:` (the
  # panel or region that shows the choice) and the owner listens to `ui--tab-list:change`
  # ({ key, value }) to show it. Without JS, the owner renders the selected tab's content visible.
  # Tabs: [{ value:, label:, tone: nil }]; `tone:` adds a status dot (success, warning, danger).
  # Between URLs, use Ui::Tabs.
  class TabList < Base
    TRACK = "inline-flex shrink-0 gap-0.5 rounded-ui-lg border border-ui-border bg-ui-surface p-0.5 font-ui"
    # 28 px tall, the 44 px touch target in a pseudo-element (8 px above and below).
    TAB = "relative inline-flex h-7 cursor-pointer items-center gap-1.5 whitespace-nowrap rounded-ui-md px-2.5 text-ui-cell text-ui-text-2 " \
          "transition-colors duration-[120ms] ease-ui hover:text-ui-text aria-selected:bg-ui-muted aria-selected:font-medium " \
          "aria-selected:text-ui-text after:absolute after:inset-x-0 after:-inset-y-2 #{FOCUS_RING}"
    TONES = { success: "bg-ui-success", warning: "bg-ui-warning", danger: "bg-ui-danger" }.freeze

    def initialize(label:, key:, controls:, tabs:, selected: nil, mono: false, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
      raise ArgumentError, "#{self.class.name} needs a tab" if tabs.empty?

      @label = label
      @key = key.to_s
      @controls = controls
      @tabs = tabs
      @selected = (selected || tabs.first[:value]).to_s
      @mono = mono
      tabs.each { |tab| choice!(:tone, tab[:tone], TONES.keys) if tab[:tone] }
    end

    private

    def selected?(tab) = tab[:value].to_s == @selected

    def tab_id(tab) = "#{@controls}-#{@key}-#{tab[:value]}"

    def list_attributes
      root_attributes(role: "tablist", aria: { label: @label }, class: TRACK,
                      data: { controller: "ui--tab-list", ui__tab_list_key_value: @key, action: "keydown->ui--tab-list#navigate" })
    end

    def tab_attributes(tab)
      { type: "button", role: "tab", id: tab_id(tab), class: [ TAB, ("font-ui-mono" if @mono) ], tabindex: selected?(tab) ? 0 : -1,
        aria: { selected: selected?(tab).to_s, controls: @controls },
        data: { value: tab[:value], ui__tab_list_target: "tab", action: "ui--tab-list#select" } }
    end
  end
end
