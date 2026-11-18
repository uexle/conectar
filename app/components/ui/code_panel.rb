module Ui
  # A code example on the graphite band (always dark, both themes): a mono kicker label, tab lists that
  # choose the variant, Copy, the code and an optional note per variant (API guide).
  # selectors: [{ key:, label:, tabs:, mono: false, strip: nil }]; below lg a selector with `strip:`
  # (its label) moves to a row of its own under the header.
  # variants: [{ match: { "lang" => "curl", "auth" => "bearer" }, code:, note: nil }]: the first one
  # is visible without JS; ui--code-panel shows the one matching every tab list and Copy copies it.
  class CodePanel < Base
    ROOT = "min-w-0 rounded-ui-lg bg-ui-graphite font-ui"
    FRAME = "overflow-hidden rounded-ui-lg border border-ui-border text-ui-text [color-scheme:dark]"
    HEADER = "flex min-h-11 flex-wrap items-center gap-x-2 border-b border-ui-border py-1.5 pe-2 ps-4 lg:flex-nowrap max-lg:ps-3"
    KICKER = "shrink-0 font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    SLOT = "flex min-w-0 items-center max-lg:grow max-lg:basis-0"
    STRIP = "flex min-w-0 items-center gap-2 max-lg:order-last max-lg:-mb-1.5 max-lg:-ms-3 max-lg:-me-2 max-lg:mt-1.5 max-lg:min-h-11 " \
            "max-lg:w-[calc(100%+1.25rem)] max-lg:max-w-none max-lg:border-t max-lg:border-ui-border max-lg:py-1.5 max-lg:ps-3 max-lg:pe-2"
    # The row scrolls sideways when the tabs do not fit; 8 px above and below keep the ring and the touch target.
    SCROLL = "-my-2 min-w-0 overflow-x-auto py-2 [scrollbar-width:none]"
    # Text and "Copiado" on desktop; below lg only the icon (32 px, 44 px touch target), the text stays for screen readers.
    COPY = "relative ms-auto inline-flex h-7 shrink-0 cursor-pointer items-center justify-center gap-1.5 rounded-ui-md border border-ui-border " \
           "bg-transparent px-2.5 text-ui-cell font-medium text-ui-text transition-colors duration-[120ms] ease-ui hover:bg-ui-muted " \
           "after:absolute after:-inset-1.5 max-lg:size-8 max-lg:px-0 #{FOCUS_RING}"
    REGION = "focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ui-accent"
    CODE = "m-0 overflow-x-auto py-3 font-ui-mono text-[13px]/[22px] text-ui-text-2 [scrollbar-width:thin] max-lg:overflow-x-hidden max-lg:text-[12px]/[20px]"
    # Below lg the lines wrap with a 2 ch hanging indent, so the page never scrolls sideways.
    LINE = "block min-h-[22px] whitespace-pre px-4 max-lg:min-h-5 max-lg:whitespace-pre-wrap max-lg:[overflow-wrap:anywhere] " \
           "max-lg:ps-[calc(0.75rem+2ch)] max-lg:pe-3 max-lg:-indent-[2ch]"
    NOTE = "border-t border-ui-border px-4 py-2.5 text-ui-cell text-ui-text-2 max-lg:p-3 max-lg:text-ui-body"

    def initialize(id:, label:, region_label:, variants:, selectors: [], **html)
      super(id: id, **html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?
      raise ArgumentError, "#{self.class.name} needs a variant" if variants.empty?

      @id = id
      @label = label
      @region_label = region_label
      @selectors = selectors
      @variants = variants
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

    def variant_attributes(variant, index)
      { hidden: !index.zero?, data: { ui__code_panel_target: "variant", match: variant[:match].to_json, code: variant[:code] } }
    end

    # One block span per line, no newline between them: the <pre> would show it twice.
    def code_lines(code) = safe_join(code.split("\n", -1).map { |line| tag.span(line, class: LINE) })
  end
end
