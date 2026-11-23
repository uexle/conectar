# The public frame of the portal (the API guide; the landing reuses it with #536): the skip link,
# the navigation, the page in the 1248 px container with side hairlines from lg, and the graphite
# footer with the theme and language buttons (.agents/references/landing/spec.md § Tokens).
class PublicFrame < ViewComponent::Base
  # 1200 of content and 24 on each side; 16 px margins and no hairlines below lg.
  CONTAINER = "mx-auto w-full max-w-[78rem]"
  HAIRLINES = "lg:border-x lg:border-ui-border"
  # The navigation (56 / 64 px and its hairline) and the page fill the viewport, so even a short page
  # needs a scroll to reach the footer. The main is a column, so a page can grow to its full height
  # (the guide does, for its navigation's hairline to run down with the container's).
  FILL = "min-h-[calc(100dvh-3.5rem-1px)] md:min-h-[calc(100dvh-4rem-1px)]"
  SKIP = "sr-only z-50 rounded-ui-md bg-ui-surface px-3 py-2 text-ui-text shadow-ui-2 focus:not-sr-only focus:fixed focus:top-2 " \
         "focus:left-2 focus:px-3 focus:py-2 #{Ui::Base::FOCUS_RING}".freeze

  # signed_in: a Platform::User on the apex (Dashboard instead of Log in and Create account);
  # current: the navigation item of this page (:docs on the guide).
  def initialize(signed_in:, current: nil)
    @signed_in = signed_in
    @current = current
  end

  def before_render
    raise ArgumentError, "#{self.class.name} needs content" if content.blank?
  end
end
