module Ui
  # An on/off that submits without JS: a checkbox drawn as a track and a thumb. `trailing: true` puts
  # the control beside the whole text (label, hint and error), for a settings row.
  class Switch < Checkbox
    CONTROL = "relative m-0 h-5 w-9 shrink-0 cursor-pointer appearance-none rounded-full border border-ui-border-strong bg-ui-muted " \
              "transition-colors duration-[120ms] ease-ui checked:border-ui-accent checked:bg-ui-accent " \
              "before:absolute before:top-0.5 before:left-0.5 before:size-3.5 before:rounded-full before:bg-ui-text-3 " \
              "before:transition-transform before:duration-[120ms] before:ease-ui checked:before:translate-x-4 checked:before:bg-ui-on-accent " \
              "disabled:cursor-not-allowed #{FOCUS_RING}"

    def initialize(trailing: false, **args)
      super(**args)
      @trailing = trailing
    end

    private

    def control_class = @trailing ? CONTROL.sub("relative", "absolute end-0 top-1/2 -translate-y-1/2") : CONTROL

    def root_class = @trailing ? "relative pe-13" : super

    def label_class = @trailing ? "flex w-full gap-2" : super

    def text_indent = @trailing ? nil : "pl-11"

    def control_attributes = super.merge(role: :switch)
  end
end
