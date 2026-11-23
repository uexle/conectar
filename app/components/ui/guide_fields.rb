module Ui
  # The fields column of an API guide call ("Campos do registro"): an h2 whose button opens and closes
  # the list (aria-expanded, aria-controls; the count in mono, a 16 px caret turned right when closed),
  # a hint and one button per field (mono key, type on the right, rule below). Open without JS and from
  # lg; ui--guide-fields closes it below lg. A field pressed (aria-pressed) marks every code line that
  # carries its key (Ui::CodePanel `keys:`), and a click on such a line presses its field.
  # Placement follows the guide page: below the examples with a hairline until xl, a 328 px column
  # with a hairline on its left from xl. fields: [{ key:, type:, rule: }] (Api::Guide::Field works).
  class GuideFields < Base
    ROOT = "border-t border-ui-border pt-6 font-ui lg:ms-10 lg:me-8 lg:pb-12 xl:m-0 xl:h-full xl:border-s xl:border-t-0 " \
           "xl:px-3.5 xl:pb-6 xl:pt-[18px]"
    INNER = "-mx-2.5 flex flex-col xl:mx-0"
    TOGGLE = "group flex min-h-11 w-full cursor-pointer items-center gap-2 rounded-ui-md px-2.5 text-start text-ui-body font-semibold text-ui-text " \
             "transition-colors duration-[120ms] ease-ui hover:bg-ui-muted focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ui-accent"
    COUNT = "font-ui-mono text-ui-caption font-normal text-ui-text-3"
    # Turned right when closed; with reduced motion it turns without the transition.
    CARET = "ms-auto inline-flex text-ui-text-3 motion-safe:transition-transform motion-safe:duration-[220ms] motion-safe:ease-ui " \
            "group-aria-[expanded=false]:-rotate-90"
    LIST = "grid grid-cols-1 gap-1 pt-1 lg:grid-cols-2 lg:gap-x-4 xl:grid-cols-1"
    HINT = "col-span-full px-2.5 pb-2 text-ui-caption text-ui-text-3"
    FIELD = "group flex w-full min-w-0 cursor-pointer flex-col gap-0.5 rounded-ui-md px-2.5 py-2 text-start transition-colors duration-[120ms] " \
            "ease-ui hover:bg-ui-muted aria-pressed:bg-ui-accent-soft focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ui-accent"
    KEY = "font-ui-mono text-ui-caption font-medium text-ui-text group-aria-pressed:text-ui-accent"
    TYPE = "ms-auto text-end text-ui-caption text-ui-text-3"
    RULE = "text-ui-cell text-ui-text-2 max-lg:text-ui-body"

    def initialize(id:, title:, fields:, hint: nil, **html)
      super(id: id, **html)
      raise ArgumentError, "#{self.class.name} needs a title" if title.blank?
      raise ArgumentError, "#{self.class.name} needs a field" if fields.empty?

      @id = id
      @title = title
      @hint = hint
      @fields = fields.map(&:to_h)
    end

    private

    def list_id = "#{@id}-list"

    def root
      root_attributes(aria: { label: @title }, class: ROOT,
                      data: { controller: "ui--guide-fields", action: "ui--code-panel:mark@window->ui--guide-fields#mark" })
    end

    def toggle_attributes
      { type: "button", class: TOGGLE, aria: { expanded: "true", controls: list_id },
        data: { ui__guide_fields_target: "toggle", action: "ui--guide-fields#toggle" } }
    end

    def field_attributes(field)
      { type: "button", class: FIELD, aria: { pressed: "false" },
        data: { key: field[:key], ui__guide_fields_target: "field", action: "ui--guide-fields#pick" } }
    end
  end
end
