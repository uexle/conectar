module Ui
  # Inline by default; `block: true` is a scrolling `<pre><code>` for call examples.
  class Code < Base
    INLINE = "rounded-ui-sm bg-ui-muted px-1 font-ui-mono text-xs text-ui-text"
    BLOCK = "block overflow-x-auto whitespace-pre rounded-ui-lg border border-ui-border bg-ui-surface p-3 font-ui-mono text-xs text-ui-text"

    def initialize(block: false, **html)
      super(**html)
      @block = block
    end

    def before_render
      raise ArgumentError, "#{self.class.name} needs content" if content.blank?
    end
  end
end
