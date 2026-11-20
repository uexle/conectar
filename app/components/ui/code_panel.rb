module Ui
  # A code example on the graphite band (always dark, both themes): a mono kicker label, tab lists that
  # choose the variant, Copy, the code and an optional note per variant (API guide).
  # selectors: [{ key:, label:, tabs:, mono: false, strip: nil, select: false }]: on the right, next
  # to Copy; below lg a selector with `strip:` (its label) moves to a row of its own under the header,
  # and one with `select: true` becomes a native select (its tabs would not fit), kept in sync.
  # variants: [{ match: { "lang" => "curl", "auth" => "bearer" }, code:, note: nil }]: the first one
  # is visible without JS; ui--code-panel shows the one matching every tab list and Copy copies it.
  # An empty code (204) shows only the note and disables Copy.
  # keys: field keys (Ui::GuideFields); a line that starts with one of them can be clicked to mark it
  # (`ui--code-panel:mark` { key }) and is marked while it carries `data-marked`.
  class CodePanel < Base
    ROOT = "min-w-0 rounded-ui-lg bg-ui-graphite font-ui"
    FRAME = "overflow-hidden rounded-ui-lg border border-ui-border text-ui-text [color-scheme:dark]"
    HEADER = "flex min-h-11 flex-wrap items-center gap-x-2 border-b border-ui-border py-1 pe-2 ps-4 lg:flex-nowrap max-lg:ps-3"
    # me-auto: the selectors and Copy sit on the right of the row.
    KICKER = "me-auto shrink-0 font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    SLOT = "flex min-w-0 items-center"
    STRIP = "flex min-w-0 items-center gap-2 max-lg:order-last max-lg:-mb-1 max-lg:-ms-3 max-lg:-me-2 max-lg:mt-1.5 max-lg:min-h-11 " \
            "max-lg:w-[calc(100%+1.25rem)] max-lg:max-w-none max-lg:border-t max-lg:border-ui-border max-lg:py-1.5 max-lg:ps-3 max-lg:pe-2"
    # The row scrolls sideways when the tabs do not fit; 8 px above and below keep the ring and the touch target.
    SCROLL = "-my-2 min-w-0 overflow-x-auto py-2 [scrollbar-width:none]"
    # Below lg, in place of tabs that would not fit: 28 px visible, the select itself 44 px tall for touch;
    # the status dot follows the chosen option (data-tone).
    SELECT_BOX = "relative inline-flex h-7 shrink-0 items-center rounded-ui-md border border-ui-border bg-ui-surface lg:hidden " \
                 "has-[:focus-visible]:outline-2 has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-ui-accent"
    SELECT = "relative -my-2 h-11 cursor-pointer appearance-none bg-transparent ps-6 pe-7 font-ui-mono text-ui-cell font-medium text-ui-text outline-none"
    DOT = "pointer-events-none absolute start-2.5 size-1.5 rounded-full data-[tone=success]:bg-ui-success " \
          "data-[tone=warning]:bg-ui-warning data-[tone=danger]:bg-ui-danger"
    CARET = "pointer-events-none absolute end-2 inline-flex text-ui-text-3"
    # Text, "Copiado" and the failure on desktop; below lg only the icon (copy, check, warning-circle; 32 px,
    # 44 px touch target), the text stays for screen readers.
    COPY = "relative inline-flex h-7 shrink-0 cursor-pointer items-center justify-center gap-1.5 rounded-ui-md border border-ui-border " \
           "bg-transparent px-2.5 text-ui-cell font-medium text-ui-text transition-colors duration-[120ms] ease-ui hover:bg-ui-muted " \
           "after:absolute after:-inset-1.5 disabled:cursor-not-allowed disabled:text-ui-text-3 disabled:hover:bg-transparent " \
           "max-lg:size-8 max-lg:px-0 max-lg:after:-inset-[7px] #{FOCUS_RING}"
    # Block flex, not inline: an inline box would sit on the text baseline and push the icon off centre.
    COPY_LABEL = "flex items-center gap-1.5"
    REGION = "focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ui-accent"
    CODE = "m-0 overflow-x-auto py-3 font-ui-mono text-[13px]/[22px] text-ui-text-2 [scrollbar-width:thin] max-lg:overflow-x-hidden max-lg:text-[12px]/[20px]"
    # Below lg the lines wrap with a 2 ch hanging indent, so the page never scrolls sideways.
    LINE = "block min-h-[22px] whitespace-pre px-4 max-lg:min-h-5 max-lg:whitespace-pre-wrap max-lg:[overflow-wrap:anywhere] " \
           "max-lg:ps-[calc(0.75rem+2ch)] max-lg:pe-3 max-lg:-indent-[2ch]"
    KEY_LINE = "group cursor-pointer data-[marked]:bg-ui-accent-soft"
    KEY = "font-medium text-ui-text group-data-[marked]:text-ui-accent"
    # Indent, an optional quote, the key, the quote and the rest (`"codigo": "PED-1042",`).
    KEY_PATTERN = /\A(\s*"?)([a-z_]+)("?(?:: ?|=).*)\z/
    NOTE = "border-ui-border not-first:border-t px-4 py-2.5 text-ui-cell text-ui-text-2 max-lg:p-3 max-lg:text-ui-body"

    def initialize(id:, label:, region_label:, variants:, selectors: [], keys: [], copyable: true, **html)
      super(id: id, **html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
      raise ArgumentError, "#{self.class.name} needs a variant" if variants.empty?

      @id = id
      @label = label
      @region_label = region_label
      @selectors = selectors
      @variants = variants
      @keys = keys
      @copyable = copyable
    end

    private

    def region_id = "#{@id}-code"

    def first = @variants.first

    def panel_attributes
      root_attributes(aria: { label: @label }, class: ROOT,
                      data: { controller: "ui--code-panel", action: "ui--tab-list:change->ui--code-panel#pick" })
    end

    def tab_list(selector)
      Ui::TabList.new(label: selector[:label], key: selector[:key], controls: region_id, tabs: selector[:tabs],
                      selected: first[:match][selector[:key].to_s], mono: selector[:mono] || false)
    end

    def copy_attributes
      { class: "contents", data: { controller: "clipboard", ui__code_panel_target: "copy", clipboard_text_value: first[:code],
                                   clipboard_copied_value: t("ui.code_panel.copied"), clipboard_failed_value: t("ui.code_panel.failed") } }
    end

    def copy_button_attributes
      { type: "button", class: COPY, disabled: first[:code].empty?, data: { action: "clipboard#copy" } }
    end

    def select_attributes(selector)
      { class: SELECT, aria: { label: selector[:label], controls: region_id },
        data: { key: selector[:key], ui__code_panel_target: "select", action: "ui--code-panel#choose" } }
    end

    def selected_tab(selector) = selector[:tabs].find { |tab| tab[:value].to_s == first[:match][selector[:key].to_s] } || selector[:tabs].first

    def variant_attributes(variant, index)
      { hidden: !index.zero?, data: { ui__code_panel_target: "variant", match: variant[:match].to_json, code: variant[:code] } }
    end

    # One block span per line, no newline between them: the <pre> would show it twice.
    def code_lines(code) = safe_join(code.split("\n", -1).map { |line| code_line(line) })

    def code_line(line)
      before, key, after = line.match(KEY_PATTERN)&.captures
      return tag.span(line, class: LINE) unless @keys.include?(key)

      tag.span(class: [ LINE, KEY_LINE ], data: { field_key: key, action: "click->ui--code-panel#mark" }) do
        safe_join([ before, tag.b(key, class: KEY), after ])
      end
    end
  end
end
