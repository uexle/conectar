module Ui
  # One toast: a short message, an optional action (the "Undo" of a delete) and a way out. The
  # container, the stack and the live insertion belong to the shell; ui--toast only counts the time,
  # pausing while the pointer or the focus is on it.
  class Toast < Base
    VARIANTS = {
      inverted: "bg-ui-text text-ui-bg shadow-ui-2",
      neutral: "border border-ui-border bg-ui-surface text-ui-text shadow-ui-1"
    }.freeze
    ROOT = "flex w-fit max-w-[min(28rem,calc(100%-2rem))] items-center gap-3 rounded-ui-lg px-3 py-2 font-ui text-ui-cell " \
           "opacity-100 translate-y-0 transition-[opacity,translate] duration-[160ms] ease-ui " \
           "starting:opacity-0 starting:translate-y-2 motion-reduce:translate-y-0 motion-reduce:starting:translate-y-0"
    ACTION = "shrink-0 rounded-ui-sm font-semibold underline underline-offset-2 hover:no-underline #{FOCUS_RING}"
    DISMISS = "-mr-1 inline-flex size-7 shrink-0 items-center justify-center rounded-ui-md hover:bg-current/10 #{FOCUS_RING}"
    ACTION_KEYS = %i[label href method data].freeze
    DURATION = 5000
    DURATION_WITH_ACTION = 8000

    def initialize(variant: :inverted, tone: nil, action: nil, duration: nil, dismissible: true, **html)
      super(**html)
      @variant = choice!(:variant, variant, VARIANTS.keys)
      @tone = tone
      @action = action
      @dismissible = choice!(:dismissible, dismissible, [ true, false ])
      @duration = duration || (action ? DURATION_WITH_ACTION : DURATION)
      validate!(duration)
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs content" if content.blank?
    end

    private

    def validate!(duration)
      if @tone
        choice!(:tone, @tone, Callout::TONES.keys)
        raise ArgumentError, "#{self.class.name}: tone: only goes with variant: :neutral" unless @variant == :neutral
      end
      raise ArgumentError, "#{self.class.name}: duration: is a number of milliseconds, 0 or more" if duration && !(duration.is_a?(Integer) && duration >= 0)
      return unless @action

      raise ArgumentError, "#{self.class.name}: action: is a hash with label:, href:, method: and data:" unless @action.is_a?(Hash) && (@action.keys - ACTION_KEYS).empty?
      raise ArgumentError, "#{self.class.name}: action: needs a label and an href" if @action[:label].blank? || @action[:href].blank?
    end

    def toast_attributes
      root_attributes(role: (@tone == :danger ? "alert" : "status"), class: [ ROOT, VARIANTS.fetch(@variant) ],
                      data: { controller: "ui--toast", "ui--toast-duration-value": @duration,
                              action: "pointerenter->ui--toast#hold pointerleave->ui--toast#release focusin->ui--toast#hold focusout->ui--toast#release submit->ui--toast#acted" })
    end

    # The tone is an icon in its color, as on Ui::Callout; the text stays readable.
    def tone_icon
      return unless @tone

      tone = Callout::TONES.fetch(@tone)
      helpers.icon(tone.fetch(:icon), class: "size-4 shrink-0 #{tone.fetch(:color)}", "aria-hidden": "true")
    end

    def action_form
      return unless @action

      helpers.button_to(@action[:label], @action[:href], method: @action.fetch(:method, :post), class: ACTION, form_class: "contents", data: @action[:data])
    end

    def dismiss_button
      return unless @dismissible

      tag.button(helpers.icon("x", class: "size-4", "aria-hidden": "true"), type: "button", class: DISMISS, aria: { label: t("ui.toast.dismiss") }, data: { action: "ui--toast#dismiss" })
    end
  end
end
