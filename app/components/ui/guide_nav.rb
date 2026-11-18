module Ui
  # Sections of an API guide. From lg: a 232 px column with a search that filters the items by text
  # (ui--guide-nav; "Nada encontrado" when none is left, and a status region announces how many are left)
  # and groups of links, the current one with aria-current and a call with its method badge. Below lg:
  # a full-width "Nesta página" select that opens the chosen section on Enter or a pointer pick; the
  # arrows only move the choice, and leaving the field puts the current section back (WCAG 3.2.2). groups: [{ label:, items: [{ label:, href:, method: nil, current: false }] }].
  # `query:` renders the search already filtered (catalog).
  class GuideNav < Base
    NAV = "flex h-full flex-col gap-0.5 border-e border-ui-border px-3 py-5 max-lg:hidden"
    SEARCH = "h-8 w-full rounded-ui-md border border-ui-border-strong bg-ui-surface pe-2.5 ps-8 text-ui-body text-ui-text placeholder:text-ui-text-3 #{FOCUS_RING}"
    GROUP = "px-2 pb-1.5 pt-3.5 font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    ITEM = "flex h-[30px] w-full items-center gap-2 whitespace-nowrap rounded-ui-md px-2 text-ui-cell text-ui-text-2 no-underline " \
           "transition-colors duration-[120ms] ease-ui hover:text-ui-text aria-[current=page]:bg-ui-muted aria-[current=page]:font-medium " \
           "aria-[current=page]:text-ui-text #{FOCUS_RING}"
    METHOD = "inline-flex h-5 w-11 shrink-0 items-center justify-center rounded-ui-sm border border-ui-border bg-ui-bg font-ui-mono text-[11px] font-medium text-ui-text-2"
    EMPTY = "px-2 py-1.5 text-ui-cell text-ui-text-3"
    SELECT_LABEL = "font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    SELECT_ACTIONS = "change->ui--guide-nav#go keydown->ui--guide-nav#browse keyup->ui--guide-nav#settle blur->ui--guide-nav#restore"
    SELECT = "h-11 w-full appearance-none rounded-ui-md border border-ui-border-strong bg-ui-surface pe-9 ps-3 text-ui-body text-ui-text #{FOCUS_RING}"

    def initialize(label:, search_label:, select_label:, groups:, query: nil, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a label" if label.blank?

      @label = label
      @search_label = search_label
      @select_label = select_label
      @groups = groups
      @query = query.to_s
    end

    private

    def root
      root_attributes(class: "font-ui lg:h-full", data: { controller: "ui--guide-nav", ui__guide_nav_one_value: t("ui.guide_nav.count.one"),
                                                          ui__guide_nav_other_value: t("ui.guide_nav.count.other"), ui__guide_nav_empty_value: t("ui.guide_nav.empty") })
    end

    def select_id = "#{@html[:id] || "guide-nav"}-select"

    # Same rule as ui--guide-nav: accents and case do not count.
    def match?(item) = normalize(item[:label]).include?(normalize(@query))

    def normalize(text) = I18n.transliterate(text.to_s).downcase.strip

    def visible?(group) = group[:items].any? { |item| match?(item) }

    def any_visible? = @groups.any? { |group| visible?(group) }
  end
end
