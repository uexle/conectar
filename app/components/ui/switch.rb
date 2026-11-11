module Ui
  # An on/off that submits without JS: a checkbox drawn as a track and a thumb. One shape only: the text
  # (label, hint and error) on the left and the control on the right edge, centred on the text, so a
  # column of switches lines up whatever the text wraps to. Ui::Checkbox keeps its box on the left.
  class Switch < Checkbox
    CONTROL = "absolute end-0 top-1/2 -translate-y-1/2 m-0 h-5 w-9 shrink-0 cursor-pointer appearance-none rounded-full border border-ui-border-strong bg-ui-muted " \
              "transition-colors duration-[120ms] ease-ui checked:border-ui-accent checked:bg-ui-accent " \
              "before:absolute before:top-0.5 before:left-0.5 before:size-3.5 before:rounded-full before:bg-ui-text-3 " \
              "motion-safe:before:transition-transform motion-safe:before:duration-[120ms] motion-safe:before:ease-ui checked:before:translate-x-4 checked:before:bg-ui-on-accent " \
              "disabled:cursor-not-allowed #{FOCUS_RING}"

    private

    def control_class = CONTROL

    def root_class = "relative pe-13"

    def label_class = "flex w-full gap-2 max-sm:w-auto max-sm:-me-13 max-sm:pe-13"

    def text_indent = nil

    def control_attributes = super.merge(role: :switch)
  end
end
