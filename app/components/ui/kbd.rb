module Ui
  class Kbd < Base
    ROOT = "inline-flex items-center rounded-ui-sm border border-ui-border px-1.5 font-ui-mono text-ui-kicker text-ui-text-2"

    def before_render
      raise ArgumentError, "#{self.class.name} needs content" if content.blank?
    end
  end
end
