module Ui
  # A modal on the native <dialog>: the browser traps the focus, closes on Esc and gives it back to
  # the trigger. ui--dialog opens it (also at load for the catalog), closes it from the veil and
  # keeps a non-dismissible one open. The header is 48 px with a hairline and the footer 56 px, the
  # actions on the right: Cancel, then the main action (Danger when it destroys).
  class Dialog < Base
    SIZES = { sm: "w-[min(400px,calc(100%-2rem))]", md: "w-[min(520px,calc(100%-2rem))]", lg: "w-[min(640px,calc(100%-2rem))]" }.freeze
    # The veil is the dialog's ::backdrop; both fade in. Reduced motion keeps only the fade.
    BACKDROP = "backdrop:bg-transparent backdrop:transition-[background-color] backdrop:duration-[220ms] backdrop:ease-ui " \
               "open:backdrop:bg-ui-veil open:starting:backdrop:bg-transparent"
    SURFACE = "overflow-hidden border border-ui-border bg-ui-surface p-0 font-ui text-ui-body text-ui-text shadow-ui-2 " \
              "opacity-0 transition-[opacity,translate,scale,display,overlay] transition-discrete duration-[220ms] ease-ui " \
              "open:opacity-100 open:starting:opacity-0 #{BACKDROP}"
    DIALOG = "#{SURFACE} m-auto max-w-none max-h-[calc(100dvh-4rem)] rounded-ui-xl scale-[.98] open:scale-100 open:starting:scale-[.98] " \
             "motion-reduce:scale-100 motion-reduce:open:starting:scale-100"
    INNER = "flex max-h-[inherit] min-h-0 flex-col"

    renders_one :trigger, ->(label:, icon: nil, leading_icon: nil, variant: :secondary, size: :md, disabled: false, **html) {
      attributes = html.deep_merge(variant: variant, size: size, disabled: disabled, aria: { haspopup: "dialog", expanded: false }, data: { action: "ui--dialog#open", "ui--dialog-target": "trigger" })
      icon ? IconButton.new(icon:, label:, **attributes) : Button.new(icon: leading_icon, **attributes).with_content(label)
    }
    renders_one :footer

    def initialize(title:, size: :md, dismissible: true, open: false, dialog_data: {}, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a title" if title.blank?

      @title = title
      @size = choice!(:size, size, SIZES.keys)
      @dismissible = choice!(:dismissible, dismissible, [ true, false ])
      @open = choice!(:open, open, [ true, false ])
      @dialog_data = dialog_data
      @uid = (@html[:id].presence || "ui-dialog-#{SecureRandom.hex(4)}").to_s
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs content" if content.blank?
    end

    private

    def title_id = "#{@uid}-title"

    def size_classes = SIZES.fetch(@size)

    def dialog_classes = [ self.class::DIALOG, size_classes ]

    def wrapper_attributes
      root_attributes(class: "inline-flex", data: { controller: "ui--dialog", action: "turbo:before-morph-element->ui--dialog#beforeMorph turbo:morph-element->ui--dialog#afterMorph", "ui--dialog-open-value": (true if @open), "ui--dialog-dismissible-value": @dismissible }.compact)
    end

    def dialog_attributes
      actions = class_names("click->ui--dialog#backdrop cancel->ui--dialog#cancel keydown->ui--dialog#keydown close->ui--dialog#closed", @dialog_data[:action])
      { id: "#{@uid}-dialog", aria: { labelledby: title_id }, class: dialog_classes,
        data: @dialog_data.merge("ui--dialog-target": "dialog", action: actions) }
    end
  end
end
