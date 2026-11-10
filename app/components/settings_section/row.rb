class SettingsSection
  # A row of a section. `:split`: the label at the left and the content at the right (a preference);
  # `:line`: the same that never wraps, the label and its hint taking what the action leaves (a
  # session, whose action stays on the right on a narrow screen); `:pair`: the same over two fixed
  # columns (a read-only value); `:stack`: the content under the label (a form). `muted:` sets a row
  # apart from the one above it.
  class Row < Ui::Base
    LAYOUTS = {
      split: "flex flex-wrap items-center justify-between gap-x-4 gap-y-2",
      line: "flex items-center justify-between gap-4",
      pair: "grid items-start gap-4 sm:grid-cols-[10rem_minmax(0,1fr)]",
      stack: "flex flex-col gap-3"
    }.freeze

    def initialize(label: nil, hint: nil, layout: :split, muted: false, **html)
      super(**html)
      @label = label.presence
      @hint = hint.presence
      @layout = choice!(:layout, layout, LAYOUTS.keys)
      @muted = muted
    end

    private

    def row_attributes = root_attributes(class: [ "px-4 py-4 text-ui-body sm:px-5", LAYOUTS.fetch(@layout), ("bg-ui-bg" if @muted) ])
  end
end
