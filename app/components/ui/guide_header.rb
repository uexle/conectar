module Ui
  # The opening of an API guide page: kicker with the brand dot, the page's only h1 (guide title),
  # a lede and, optionally, a `[+]` note (the public guide says its example is fictional).
  class GuideHeader < Base
    KICKER = "inline-flex items-center gap-2 font-ui-mono text-ui-kicker uppercase tracking-[0.06em] text-ui-text-3"
    TITLE = "text-[28px]/[32px] font-semibold text-ui-text lg:text-[32px]/[40px]"
    LEDE = "max-w-[64ch] text-ui-section text-ui-text-2"
    NOTE = "max-w-[64ch] font-ui-mono text-ui-cell text-ui-text-3"

    def initialize(kicker:, title:, lede: nil, note: nil, **html)
      super(**html)
      raise ArgumentError, "#{self.class.name} needs a title" if title.blank?

      @kicker = kicker
      @title = title
      @lede = lede
      @note = note
    end
  end
end
